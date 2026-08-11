# Lesson 1 — Understanding the Project Before You Write a Line of Code

**Project:** NovaPay AI Platform Service — an internal, human-in-the-loop remediation assistant running on your Kubernetes platform.
**Where this file lives:** `novapay-platform/docs/lesson_01_understanding_the_project.md`
**Today's rule:** no terminal, no code editor. We are building the *mental model* first. If the model is clear, the code writes itself later. If it isn't, no amount of Terraform will save us.

---

## The five questions

You've passed this lesson when you can answer these out loud, with no notes, to another engineer:

1. What problem does this project solve?
2. Where — exactly — does the AI sit, and what is it *not* allowed to do?
3. Why is this running on Kubernetes instead of being a serverless Lambda or a chatbot?
4. Where does Python fit, and why is it a small, boring role rather than "machine learning"?
5. How does this keep you a **Platform Engineer**, not an MLOps engineer?

That's it. Five answers. Everything we build over the next two weeks is in service of you being able to say them convincingly across a table from a principal architect.

---

## What we are deliberately *not* doing today

You'll see these names below. You do **not** need to understand how any of them work yet:

Terraform · EKS · IRSA · ArgoCD · Bedrock · AgentCore · GitHub Actions · Prometheus · Calico network policies · Secrets Manager.

Today they're just labels on boxes. We learn each box when we build it.

---

## The problem — start from a night you already recognize

You've lived this one, so we don't have to invent it.

It's 2:15 AM. You're on-call for a platform serving 40-plus engineering teams. Your phone lights up:

> **Production deployment unhealthy.**

That alert is almost useless on its own. Before you can *do* anything, you have to answer a pile of questions:

- Which deployment? Which namespace?
- Did someone merge a Terraform change tonight?
- Did the image tag change?
- Is it a rollout stuck at one replica instead of three?
- Is it IAM? Storage? A NetworkPolicy that quietly blocked traffic?

You spend the first fifteen minutes not *fixing* anything — just gathering context. Half-asleep, in a hurry, across five browser tabs.

Here's the honest observation that the whole project rests on: **detecting the problem was never the slow part.** Monitoring already does that in seconds. The slow, expensive part is everything *after* the alert — the triage, the "what changed," the drafting of a fix. And it's expensive in the one currency a bank actually feels: senior engineer time, at the worst possible hour.

That's the pain we're selling to an interviewer. It's real, it's specific, and you can describe it from memory because you've been the one holding the pager.

---

## Where the AI actually goes

Most people, when they hear "AI for operations," imagine the AI *fixing production by itself.* That is **not** what we're building — and *why* we hold the AI back is itself one of your strongest interview points. Senior interviewers aren't only asking *what* you built; they're testing your *judgment*. Being able to explain why you deliberately refused to let the AI change production on its own — and what you did instead — is exactly the kind of answer that marks you as a senior engineer rather than someone who just wired up a demo.

Here's the shape:

```
Alert arrives
     │
     ▼
AI reads it, gathers context, TRIAGES
     │
     ▼
AI DRAFTS a remediation (a Terraform patch → a GitHub Pull Request)
     │
     ▼
A human engineer reviews the PR
     │
     ▼
Human approves → merge
     │
     ▼
ArgoCD reconciles the change into the cluster
```

Here's what the AI actually does when an alert comes in. It reads the alert, works out what's most likely wrong, and points to the specific thing it thinks is misconfigured. Then it writes a suggested fix and opens a Pull Request that explains what it found, why it thinks that's the cause, and how risky the change would be.

So the investigation and the diagnosis — that's the real work the AI is doing. Opening a Pull Request is just how it hands that work to you. Think of it like a capable teammate who can suggest changes but isn't allowed to merge them. The one thing it can't do is apply the fix itself; it has no access to change the cluster directly.

That matters because the AI can be wrong — maybe its fix is misconfigured, maybe it misread the problem. So before its suggestion goes anywhere, the same checks run on it that you'd run on any teammate's Pull Request. First, automated checks in CI: `terraform plan`, linting, and the Checkov/tfsec scans you already use. Then a human reads it and decides. A bad or hallucinated fix gets stopped at one of those two gates, well before it reaches production.

That's the whole safety idea in one line: the AI suggests, CI checks, a human approves. Nothing changes the cluster until a person says yes — and being able to explain that clearly is what tells an interviewer this is a system a bank could actually run.

---

## Why we refuse to let it auto-fix

Imagine the model, doing its confident best, drafts this:

```
kubectl delete namespace production
```

Would you let that run unattended at 2 AM? Never. One bad generation and you've deleted the thing you were paged to protect.

So we don't ask the AI to be trustworthy. We architect it so it *can't* cause harm even when it's wrong. It writes to a Pull Request — a proposal that sits, visible and diff-able, until a human says yes. That's not a limitation we're apologizing for. It's the feature.

**Interview pivot** — when someone asks "weren't you worried about the AI breaking things?":
> "The agent never had write access to the cluster. Its only output was a Pull Request. A human reviewed every change before ArgoCD reconciled it. We designed the blast radius to be zero by construction, not by trusting the model."

---

## END-TO-END SYSTEM FLOW

Don't memorize this. Just follow the flow once:

```
Kubernetes app misbehaves (on EKS)
        │
        ▼
Prometheus / CloudWatch notices  ← your monitoring stack
        │
        ▼
Alert lands at a small Python service (a pod on EKS)
        │
        ▼
That pod calls AWS Bedrock  ← using IRSA, so NO static credentials ever exist
        │
        ▼
Bedrock returns a structured, validated draft remediation
        │
        ▼
Python service opens a GitHub Pull Request
        │
        ▼
Platform Engineer reviews & approves
        │
        ▼
ArgoCD reconciles the merged change (GitOps)
```

Every technology on your résumé has exactly one job in that line, and none of them are there because they're fashionable. That's the story you'll walk an interviewer through on a whiteboard.

---

## The Role of Python in this Remediation Flow: You are not Behind. We will build Together!

I know Python is the part that makes you tense. Let me take some pressure off, because your instinct about your own weakness is louder than the reality of what this job needs.

Here's the clean mental split:

- **Terraform builds *things*.** "Create an EKS cluster. Create an IAM role." Nouns.
- **Python builds *behavior*.** It's the logic that runs when an alert arrives: it calls Bedrock so the LLM can read the alert, decide what to do, and draft a fix — then Python takes that draft and acts on it (like opening the Pull Request). Verbs.

The Python service we build is small and boring on purpose: it receives an alert as JSON, validates the JSON's format and confirms it has the fields it needs, and hands the important bits to Bedrock. That's most of it. (We won't list those fields here — designing the alert's shape is Lesson 2 work. For Lesson 1, the only idea is: check it's valid and has what we need.) There is **no machine learning here** — you are not training anything, tuning anything, or touching a GPU. You're writing a tidy little service that validates its input and calls the Bedrock API. That is squarely within reach, and we'll build it one small piece at a time.

---

## Why this keeps you a Platform Engineer, not an MLOps engineer

This is the strategic core, so read it twice.

You are **not** repositioning as someone who trains and serves models. You are positioning as **the Platform Engineer who can host an AI workload safely** on real infrastructure — with proper identity, network isolation, monitoring, and GitOps. That's a much smaller, more honest jump from where you already are, and it's exactly the phrasing showing up in 2026 job descriptions: *"can you deploy and operate AI systems?"* — not *"can you build them from scratch?"*

That's also why your headline should be something like **"Senior Platform Engineer | Kubernetes · AWS · GitOps"** with AI-workload hosting as a proven capability underneath — and why we're keeping "ML" *out* of the title. There is no ML in this project, and claiming it just invites questions you never meant to answer.

---

## How this makes your five résumé bullets defensible

Each bullet maps to a concrete thing you will have actually built and can describe end-to-end:

1. **Bedrock + ArgoCD + Terraform + GitHub Actions automating an LLM-powered infra service** → the whole pipeline above, provisioned by Terraform, shipped by GitHub Actions.
2. **GitOps with ArgoCD + drift reconciliation** → ArgoCD is what actually applies the approved change and heals drift in the cluster.
3. **Multi-account Landing Zone: IAM, Organizations, centralized logging, least-privilege** → your existing Module 03 (organizations / SCP / account-baseline) is *this bullet*, with the workload running in one account and CloudTrail centralized to a logging account.
4. **Prometheus + Grafana + CloudWatch monitoring the AI workload** → the same stack that fires the alert also watches the health of the AI service itself.
5. **IRSA + Secrets Manager + network policies to eliminate static credentials** → the pod calls Bedrock via IRSA (no keys), pulls its GitHub token from Secrets Manager, and is fenced in by Calico network policies.

Notice bullet 3 is *already mostly done.* We are reusing, not rebuilding.

---

## How this slots into what you already have

Your `novapay-platform` repo is the home. Nothing here asks you to start a new tree:

```
novapay-platform/
├── terraform/     → landing-zone (your Module 03 lives here), eks, irsa, monitoring, secrets
├── kubernetes/    → the AI service's manifests
├── ci-cd/         → GitHub Actions (plan on PR, apply on merge)
├── monitoring/    → kube-prometheus-stack config
└── docs/          → these lessons (this file is here)
```

When we build the Landing Zone Terraform — which is our next big chunk after the Python service — your `organizations`, `scp`, and `account-baseline` modules will drop right into the `terraform/modules/` layout you already have. So we'll be building *with* your repo structure, not inventing a new one.

---

## The rule that keeps this honest

Everything we generate gets verified before it's trusted. Every pip package checked against PyPI, every Terraform resource checked against the AWS provider docs, every AWS API confirmed to exist — *before* it goes in a file. We've already caught two fabrications this week doing exactly that (a Python package that doesn't exist, and three Bedrock Terraform resources that aren't real). That discipline isn't paranoia; it's the thing that lets you defend every line under questioning, because you know it's real.

---

## What Lesson 2 builds

One small box. Just this:

```
A sample alert (JSON)
      │
      ▼
A few lines of plain Python that read it and inspect it
```

We'll write a tiny JSON file that represents a monitoring alert, read it with basic Python, look at what's inside, and start to *feel* why we'll want a validation library later. No Bedrock, no EKS, no cloud spend — nothing that costs a cent. Just you and a small, winnable Python step, so the first thing you build is a confidence win, not a wall.

---

## Your target: the one sentence

When you can say this cleanly and mean every word, you're ready for the interview version:

> "I built an AI-assisted platform service on EKS. A Python microservice received monitoring alerts, validated them, gathered the relevant context, and called Amazon Bedrock to generate a proposed remediation as a GitHub pull request. The agent never touched the cluster directly—every change was reviewed and approved by an engineer before ArgoCD deployed it through our GitOps pipeline. The service ran using IRSA with no long-lived AWS credentials and was deployed in a dedicated Landing Zone workload account."

That's Lesson 1. When you're ready, say the word and we'll build the little Python step in Lesson 2.