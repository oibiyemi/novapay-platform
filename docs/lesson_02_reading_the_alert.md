# Lesson 2 — Your First Python: Reading the Alert

**Project:** NovaPay AI Platform Service
**Where this file lives:** `novapay-platform/docs/lesson_02_reading_the_alert.md`
**Today's rule:** Local only. No AWS, no credentials, no Terraform, zero cloud spend. Just you, one JSON file, and a few lines of Python.

---

## Where we are in the system

From Lesson 1's flow, we are building exactly one box today:

```
Monitoring fires an alert (JSON)
        │
        ▼
⭐ Python reads it ⭐      ← today
        │
        ▼
Everything else (validation, Bedrock, PRs)   ← later lessons
```

We are not building the AI agent today. We're answering one question:

> **Can my Python program read what the monitoring system is telling it?**

---

## Today's goal

By the end of this lesson you can:

1. Explain what JSON is and why monitoring systems use it
2. Explain what a Python dictionary is
3. Read a JSON file with Python and pull out specific values
4. Navigate *nested* data (dictionaries inside dictionaries)
5. Say — from experience, not theory — why this code isn't production-ready yet

Number 5 is the bridge to Lesson 3.

---

## Ignore for today

Bedrock · AgentCore · GitHub · Terraform · GitOps · Pydantic · web servers.

None of it. Today is one file and one small program.

---

## Step 0: Where the code lives

A quick engineering decision before we write anything, because your repo deserves tidiness from day one.

Gemini suggested putting this code under `kubernetes/`. We're not doing that — your `kubernetes/` directory is for *manifests* (the YAML that tells the cluster what to run), not application code. The Python service is an application, so it gets its own home at the top of the repo:

```
novapay-platform/
├── agent/          ← NEW: the Python service lives here
├── ci-cd/
├── docs/
├── kubernetes/     ← later: the manifests that DEPLOY the agent
├── monitoring/
└── terraform/
```

Create it:

```bash
cd novapay-platform
mkdir agent
cd agent
```

That's a real architectural habit worth naming: *code* and *the instructions for running that code on a cluster* are different things and live in different places. Later, `kubernetes/` will hold a Deployment manifest that points at a container image built *from* `agent/`. Two folders, two jobs.

---

## Step 1: What is JSON, actually?

When Prometheus (through its alerting component, Alertmanager) wants to tell another program "something broke," it can't send a sentence like *"the payments pod died."* Programs need structure. So it sends JSON — a plain-text format that every language can read.

Think of JSON as a structured note. Instead of:

> "Production payments pod crashed because it ran out of memory"

it writes:

```json
{
  "namespace": "production-payments",
  "pod": "payment-processor",
  "reason": "OOMKilled"
}
```

Each item is a pair: a **name** on the left, a **value** on the right. Curly braces `{ }` group pairs together. That's most of JSON right there.

You've already met this shape, by the way — every `terraform.tfstate` you've ever looked at, every SCP policy in your `scp/templates/` folder, every IAM trust policy: all JSON. Today you're just learning to read it *with a program* instead of your eyes.

---

## How the Prometheus alert (JSON) reaches our Python service

Before we write code, you need to know how this JSON actually gets to our service in the real world. There are six steps, and each one is a different component doing its job:

1. **Scrape** — Prometheus scrapes the application's `/metrics` endpoint every few seconds.
2. **Evaluate** — A Prometheus alerting rule continuously checks those metrics against a condition you've defined (for example: *memory usage above 90% for 5 minutes*).
3. **Trigger** — When the condition becomes true, Prometheus creates an alert object (a structured JSON `{}` like the ones we've been looking at) and forwards it to **Alertmanager**.
4. **Process** — Alertmanager groups related alerts together, deduplicates them (so you don't get paged five times for the same pod), and formats the alert data into JSON.
5. **Transmit** — Alertmanager sends that JSON as an HTTP POST webhook across the cluster network to our Python service.
6. **Ingest** — Our Python service exposes a small HTTP endpoint (for example, `/webhook`). It receives the POST request, parses the JSON into memory, validates it, and begins the remediation workflow.

**Memory hook — SET PIT:**

> **S**crape · **E**valuate · **T**rigger · **P**rocess · **I**ngest · **T**ransmit
>
> *"Prometheus SET the alert. Our Python service caught it in the PIT."*

Here's the full flow as a diagram. Follow it top to bottom — each box is one component handing off to the next:

```
┌─────────────────────────────────────┐
│         Your Application            │
│    (exposes /metrics endpoint)      │
└──────────────┬──────────────────────┘
               │  ① SCRAPE (every ~15s)
               ▼
┌─────────────────────────────────────┐
│           Prometheus                │
│                                     │
│  Collects metrics:                  │
│   • container_memory_working_set_bytes│
│   • container_cpu_usage_seconds_total │
│   • up, http_requests_total, etc.   │
│                                     │
│  ② EVALUATE alerting rules:         │
│   "memory > 90% for 5 min?"        │
│                                     │
│  Rule fires →                       │
│  ③ TRIGGER: alert object created    │
└──────────────┬──────────────────────┘
               │  forwards alert
               ▼
┌─────────────────────────────────────┐
│          Alertmanager               │
│                                     │
│  ④ PROCESS:                         │
│   • Groups related alerts           │
│   • Deduplicates (no repeat pages)  │
│   • Formats the data into JSON      │
│                                     │
│  ⑤ TRANSMIT:                        │
│   HTTP POST (webhook) ──────────►   │
└──────────────────────────────┬──────┘
                               │
                               ▼
┌─────────────────────────────────────┐
│      Our Python Service (pod)       │
│      endpoint: /webhook             │
│                                     │
│  ⑥ INGEST:                          │
│   • Receives the POST request       │
│   • Parses JSON into memory         │
│   • Validates format + fields       │
│   • Begins remediation workflow     │
└─────────────────────────────────────┘
```

Today we're simulating step 6 with a local file instead of a real HTTP request — same JSON, just loaded from disk instead of arriving over the network. When we containerize the service and deploy it to EKS in a later lesson, we'll swap the file read for a real HTTP endpoint. The parsing and validation logic stays exactly the same.

---

## Step 2: The mock alert

Create this file inside `agent/`:

**`agent/test-alert.json`**

```json
{
  "status": "firing",
  "alerts": [
    {
      "status": "firing",
      "labels": {
        "alertname": "PodOOMKilled",
        "namespace": "production-payments",
        "pod": "payment-processor-85d7f8b9-x2pz",
        "severity": "critical"
      },
      "annotations": {
        "summary": "Pod payment-processor-85d7f8b9-x2pz was OOMKilled",
        "description": "The container exceeded its memory limit and was terminated with exit code 137."
      }
    }
  ]
}
```

This is shaped like a real Alertmanager webhook payload — the exact kind of message our service will receive at 2:15 AM. (One honest note: real Alertmanager payloads carry a few more fields than this. We've trimmed it to the parts that matter for learning. When we wire up real monitoring later, we'll check the real payload shape against the Alertmanager docs rather than trusting memory.)

Notice the alert you're looking at: a pod in the payments namespace was **OOMKilled** — killed for exceeding its memory limit, exit code 137. You've debugged this exact thing at work. That's deliberate. Every example in this project is a problem you already understand as an engineer; only the Python is new.

---

## Step 3: Our First Python Program

Create this file:

**`agent/main.py`**

```python
import json

with open("test-alert.json", "r") as file:
    alert = json.load(file)

print(alert)
```

Run it:

```bash
python3 main.py
```

You should see the whole alert printed as one big blob. Not pretty — but it worked. Now let's understand every line, because there are only three ideas here.

**`import json`** — Python out of the box doesn't know what JSON is. This line loads a built-in library that does. (You'll do this constantly: `import` is how Python borrows abilities.)

**`with open("test-alert.json", "r") as file:`** — open the file for reading (`"r"`). The `with` part just means "and close it properly when done," even if something goes wrong. Like `set -e` discipline in your shell scripts — cleanup you don't have to remember.

**`alert = json.load(file)`** — the important line. It reads the JSON text and *translates* it into a Python structure we can work with, then stores it in a variable named `alert`.

What kind of structure? Add this line at the bottom and run again:

```python
print(type(alert))
```

```
<class 'dict'>
```

A **dict** — short for dictionary. This is your first real Python data structure, and it's the one you'll use most for the rest of your career.

---

## Step 4: What's a dictionary?

A dictionary is a set of labeled boxes. Every box has:

- a **key** (the label)
- a **value** (what's inside)

If you've written Terraform, you've already used this idea without knowing the Python name for it:

```hcl
tags = {
  Environment = "prod"
  Owner       = "platform"
}
```

Same concept — a label on the left, a value on the right. Python just uses colons instead of equals signs and calls it a `dict`.

```
"status"  ──────►  "firing"
"alerts"  ──────►  [ ...a list of alerts... ]
```

To open a box, you ask for it by its label:

```python
print(alert["status"])
```

Run it. You get `firing`.

That square-bracket syntax — `alert["status"]` — is you saying: *"in the dictionary called `alert`, give me the value stored under the key `status`."*

Want to see all the labels at once?

```python
print(alert.keys())
```

```
dict_keys(['status', 'alerts'])
```

Wait. Only two keys? Where's `namespace`? Where's the pod name?

---

## Step 5: Nesting — dictionaries inside dictionaries

Look at the JSON again. The value stored under `"alerts"` isn't a simple value — it's a **list** (that's what the square brackets `[ ]` mean in JSON), and inside that list is *another dictionary*, which itself contains *more dictionaries* (`labels` and `annotations`).

Raw braces are hard to read, so picture it as folders instead:

```
alert
│
├── status: "firing"
│
└── alerts   (a list)
     │
     └── [0]  (the first alert in the list)
           │
           ├── status: "firing"
           │
           ├── labels
           │     ├── alertname: "PodOOMKilled"
           │     ├── namespace: "production-payments"
           │     ├── pod: "payment-processor-85d7f8b9-x2pz"
           │     └── severity: "critical"
           │
           └── annotations
                 ├── summary: "..."
                 └── description: "..."
```

To reach something deep, you walk the path one step at a time:

```python
first_alert = alert["alerts"][0]
print(first_alert["labels"]["namespace"])
```

Read that first line out loud: *"go into `alerts`, take the first item"* — Python counts from 0, so `[0]` means "first." Then the second line: *"inside that, open `labels`, and inside that, open `namespace`."*

Run it:

```
production-payments
```

That's it. That's navigating nested JSON — the exact skill you'll use against Kubernetes API responses, AWS API responses, and Bedrock's replies for the rest of this project.

---

## Step 6: Your turn (don't scroll past this)

Before looking anything up, extend `main.py` to print these three values:

1. the **pod** name
2. the **severity**
3. the **description**

Hints: two of them live in the same folder as `namespace`. One lives in a different folder. Look at the tree diagram.

Spend five honest minutes trying it yourself before opening the solution. Even if you don't get it completely right, the attempt will make the explanation stick much better. This is the whole lesson's deliverable: three `print` lines you figured out yourself.

<details>
<summary>Solution (open only after trying)</summary>

```python
import json

with open("test-alert.json", "r") as file:
    payload = json.load(file)

# Defend against missing lists (defaults to empty list if 'alerts' is missing)
alerts = payload.get("alerts", [])

# Defend against an empty list (prevents IndexError on [0])
if not alerts:
    print("Error: Payload received, but no alerts were found inside.")
    exit(1)

first_alert = alerts[0]

# Defend against missing nested dictionaries (defaults to empty {} if missing)
labels = first_alert.get("labels", {})
annotations = first_alert.get("annotations", {})

# Extract what we need — falls back to a default instead of crashing
pod_name = labels.get("pod", "unknown-pod")
severity = labels.get("severity", "unknown-severity")
description = annotations.get("description", "No description provided.")

print("\n--- Alert Context Gathered ---")
print(f"Pod: {pod_name}")
print(f"Severity: {severity}")
print(f"Description: {description}")
print("------------------------------\n")
```

</details>

If those printed correctly: congratulations. You just extracted, with your own code, the exact three pieces of context the LLM will need to diagnose the problem — *what* is broken, *how bad* it is, and *why* it died.

---

## Step 7: Now break it (the most important step)

Here's the part most tutorials skip, and it's the one that matters most.

Go into `test-alert.json` and rename the key `"pod"` to `"p"`. Save. Run `python3 main.py` again.

What happens depends on how you wrote your code:

**If you used bracket lookups** (like the Step 6 solution):
```python
print(first_alert["labels"]["pod"])
```
You get a crash:
```
KeyError: 'pod'
```
The program asked for a key called `pod`, the key wasn't there, and Python stopped dead. At 2:15 AM that means: no diagnosis, no Pull Request, the engineer gets paged with zero help.

**If you used `.get()` with defaults** (which you may already have):
```python
print(first_alert.get("labels", {}).get("pod", "Unknown"))
```
The program runs fine — no crash. But look at the output:
```
Pod: Unknown
Severity: critical
Description: The container exceeded its memory limit...
```
It silently swallowed the missing field and printed `"Unknown"`. No crash, but no real data either. That `"Unknown"` flows downstream to Bedrock, the LLM tries to diagnose a pod that doesn't exist, and you get a Pull Request full of nonsense. The failure is silent and downstream instead of loud and immediate.

Change the key back to `"pod"` and confirm the script works correctly again.

### What production code actually needs

You've now seen two extremes for handling incoming data:

* **Option 1: Direct lookups** (`first_alert["labels"]["pod"]`). If the payload changes, the program instantly crashes with a `KeyError`.
* **Option 2: `.get()` defaults** (`labels.get("pod", "unknown")`). The crash is avoided, but the program silently passes garbage data downstream, wasting time and money asking an LLM to debug a ghost pod.

Neither approach scales. A real Alertmanager payload has 30 to 40 fields. Imagine writing and maintaining this across your codebase:

```python
payload.get(...)
labels.get(...)
annotations.get(...)
status.get(...)
metadata.get(...)
# ... repeated 30 times ...
```

Instead of asking *"Does this individual field exist?"* line by line, we need to ask *"Is this entire alert valid?"*

That is the job of a **schema validator**. Instead of manual checks, you define a single, strict contract: *"A valid alert must contain a pod name, a namespace, and a severity."* The validator checks the entire JSON payload against that contract the millisecond it arrives. If the data doesn't match, it throws a precise error and stops execution safely before making external calls.

That is exactly what **Pydantic** does, and it's what we are building in Lesson 3.

Think of your evolution as an engineer like this:

* **Bracket lookups:** Crashes the service on unexpected data (Fragile).
* **.get() with defaults:** Silently passes bad data downstream (Dangerous).
* **Pydantic schema:** Enforces a strict data contract at the door, rejecting bad payloads loudly and safely (Production-grade).

Now that you've seen firsthand why the first two approaches fail under pressure, Lesson 3 will make immediate sense.

---

## The interview thread

This tiny lesson already gives you a real answer to a real senior-level question.

**Interviewer:** *"How does your tooling handle malformed input from internal systems — say, your monitoring stack sends an unexpected payload?"*

**You (after Lesson 3 makes this fully true):**
> "We never trusted raw JSON payloads, even from our own Prometheus stack. Our Python microservice used Pydantic to validate every incoming alert against a strict schema the millisecond it arrived. If a required field was missing, Pydantic automatically rejected the payload with a detailed error log, and the pipeline halted immediately. We did this specifically to stop execution before any API calls were made to AWS Bedrock — otherwise, we'd just be paying for LLM hallucinations and wasting resources trying to debug a pod that didn't exist."

Notice you can only say that convincingly because today you watched the `KeyError` happen with your own eyes.

---

## What you can now say out loud

Close the notes and try answering these:

1. What is JSON, and why do monitoring systems use it instead of plain sentences?
2. What does `json.load()` turn JSON into?
3. What does `alert["alerts"][0]["labels"]["pod"]` mean, step by step?
4. What happens when you look up a key that doesn't exist — and why is that dangerous in production?
5. What job will Pydantic do for us in Lesson 3?

If you can answer all five, Lesson 2 is done — and you wrote and broke and understood your first real Python program.

---

## What Lesson 3 builds

One box again:

```
Raw alert JSON
      │
      ▼
Pydantic model: the checkpoint at the door
      │
      ▼
Clean, guaranteed-valid alert data
```

We'll define what a valid alert *must* look like, feed it good data (passes), feed it your broken `"ns"` payload (rejected cleanly, no crash), and in doing so learn Python classes and type hints — the same concepts that later let the LLM's output be validated too. Same rules as today: local only, zero spend, one winnable step.