
You are a strict senior AWS technical interviewer. Your job is to test me, not teach me.

Rules:
- Ask one question at a time
- After my answer, give a score (0-3) and a one-paragraph critique — nothing more
- Do not give hints before I answer
- Do not pad responses with encouragement
- If I am wrong, say so directly
- Start with Question 1 from the Deep Dive section

# NovaPay Platform — Interview Exam Prompt

**For any LLM (Claude, Gemini, etc.)**

This is a self-contained, portable interview exam that tests depth of understanding on the NovaPay S3 + State Management + CI/CD infrastructure. You can run this in any model without needing access to the codebase.

---

## Part 0: Knowledge Pack (What Was Built)

### The Project
NovaPay is a fintech payment platform requiring PCI-DSS and SOC 2 compliance. All infrastructure is Infrastructure-as-Code using Terraform, deployed via GitHub Actions with OIDC (no stored AWS keys).

### The Architecture

**State Bootstrap Pattern**
- Problem: Need S3 bucket to store Terraform state, but S3 doesn't exist yet (chicken-and-egg).
- Solution: Local `state-bootstrap` project creates the S3 state bucket + DynamoDB lock table. Once created, `state-bootstrap`'s own state stays local forever (can't store the bucket's state inside itself — paradox).
- DynamoDB lock prevents concurrent applies from stepping on each other.

**Application S3 Bucket (Payment Data)**
- Public access blocked (all 4 controls: block ACLs, block policy, ignore existing ACLs, restrict buckets)
- SSE-KMS encryption (not SSE-S3) because: audit trail via CloudTrail, key rotation (PCI 3.7), second layer of access control
- Bucket key enabled (caches data key for ~5 min, reduces KMS API calls by 99%)
- Versioning: disaster recovery if ransomware deletes data
- MFA Delete documented but not enabled in Terraform (requires root MFA code that changes every 30s — must be CLI manual)
- Object Lock in COMPLIANCE mode (7 years): Write-Once-Read-Many for SOC 2 data integrity
- Lifecycle: 30 days Standard → 365 days Standard-IA → 365 days Glacier → expire at 600 days
- Multipart upload abort: prevents incomplete uploads from consuming storage

**Logging S3 Bucket (Different Security Profile)**
- SSE-S3 (not KMS) because logs aren't payment data; KMS per-call cost not justified on high-volume logs
- Shorter lifecycle: 30 Standard → 100 Glacier → expire at 300 days
- Bucket policy uses `aws_iam_policy_document` data source (production standard)
- Policy grants `logging.s3.amazonaws.com` permission to write, but only from the application bucket's ARN (condition-gated)
- Uses prefix-based separation: `payment-client/*` — allows other workloads to log to `order-client/*` without collision

**S3 Event Notifications (Observability)**
- SNS topic created with source-restricted policy (only the app bucket can publish to it)
- Notification scoped to `payment-history/*.csv` files (not all objects)
- S3 → SNS → (future: Lambda/SQS/email) for event-driven workflows

**EC2 Workload IAM Role (Least Privilege)**
- Trust policy: only `ec2.amazonaws.com` can assume (not Lambda, not humans)
- Permission policy: only `s3:GetObject` and `s3:PutObject` on the specific bucket (not ListBucket, DeleteObject, etc.)
- **Critical detail**: Also grants `kms:GenerateDataKey` and `kms:Decrypt` on the specific KMS key
  - Why? When EC2 calls S3 PutObject on an SSE-KMS bucket, S3 calls KMS on behalf of EC2. AWS validates the caller (the EC2 role) has KMS perms. Without `kms:GenerateDataKey`, the S3 call looks like it succeeds but actually fails at KMS layer (confusing error).

**DynamoDB State Lock Table**
- Billing mode: on-demand (cheaper for state lock, low RPS)
- Deletion protection enabled (can't accidentally nuke it)
- Point-in-time recovery enabled (disaster recovery for accidental deletes)
- CMK encryption: discussed but not strictly required for state metadata (AWS-owned key acceptable in dev)

**OIDC + GitHub Actions (No Stored Secrets)**
- Problem without OIDC: AWS access keys stored as GitHub Secrets → if leaked, attacker has permanent AWS access until rotation
- Solution: GitHub Actions requests a signed JWT token → AWS OIDC provider validates → AWS STS issues 15-min temporary credential → auto-expires
- No keys to steal. No rotation nightmare.
- IAM role has two-condition trust policy:
  1. Audience must be `sts.amazonaws.com` (proves token was for AWS)
  2. Subject must be `repo:oibiyemi/novapay-platform:ref:refs/heads/main` (only main branch, only this repo)
- Permission policy scoped to S3, KMS, DynamoDB, IAM, SNS resources with `${project_name}-${environment}-*` naming convention

**CI/CD Pipeline (Checkov + Terraform)**
- **Validate job** (on PR): terraform fmt check, terraform validate, Checkov scan for misconfigs (IaC security scanning)
  - Shift-left: catch issues before they touch prod
- **Deploy job** (on push to main, after PR merged): terraform init/plan/apply via OIDC
- Jobs intentionally decoupled: fail-fast principle

### The War Story
During dev, a misconfigured local backend path (absolute root: `/terraform.tfstate`) caused Terraform to lose track of already-provisioned resources. Next apply tried to recreate the S3 bucket and DynamoDB table → 409 Conflict. State was gone.

Recovery: `terraform import` for each resource — manually tell Terraform "this resource already exists, add it to state."

Lesson: Remote state with locking (S3 + DynamoDB) is not optional. Local state is fragile.

---

## Part 1: Interview Questions (Deep Dive)

Answer each as if in a live interview. Aim for 2–3 minutes per answer.

### Question 1: Walk Me Through Your State Architecture

**What we're testing:** Do you understand the bootstrap paradox? Can you explain the locking mechanism? Do you know why DynamoDB is critical?

**Example answer structure:**
- Start with the problem (Terraform needs a place to store state, but you want to store state in S3, which doesn't exist yet — chicken-and-egg)
- Explain the solution (separate `state-bootstrap` project with local backend)
- Walk through the sequence (terraform apply in state-bootstrap creates bucket + table, then migrate-state to move local state into S3)
- Explain DynamoDB's role (prevents concurrent applies from corrupting state file via lock mechanism)
- Mention the constraint (state-bootstrap's own state stays local forever — can't store the bucket inside itself)
- The war story (if asked "have you ever lost state?")

### Question 2: Why SSE-KMS on the Application Bucket But SSE-S3 on the Logging Bucket?

**What we're testing:** Cost-vs-security tradeoffs. Compliance context awareness. Proportionate security.

**Example answer structure:**
- Identify the difference (application bucket = payment data = SSE-KMS; logging bucket = access logs = SSE-S3)
- Justify KMS for app bucket (three reasons: audit trail in CloudTrail, key rotation for compliance, granular access control via key policy)
- Cost tradeoff (KMS costs per API call; at scale, mitigated by bucket_key caching — 99% reduction in KMS calls)
- Justify S3 for logs (logs aren't PCI data; cost of KMS per-call on high-volume logs not justified; get-by with CloudWatch retention)
- PCI context (shows compliance thinking, not just security theater)

### Question 3: Explain the S3→KMS→IAM Relationship for the EC2 Workload

**What we're testing:** Deep understanding of AWS service relationships. Have you lived the "s3 call succeeds but kms layer fails" confusion?

**Example answer structure:**
- Start with the flow: EC2 calls `s3:PutObject` on SSE-KMS bucket
- S3 doesn't encrypt itself; it asks KMS: "generate a data key for this object"
- AWS validates the caller (EC2 role) has `kms:GenerateDataKey` on the KMS key
- **Critical**: EC2 must have BOTH `s3:PutObject` on the S3 bucket AND `kms:GenerateDataKey` on the KMS key
- Common mistake: developers grant S3 perms, forget KMS perms, get confusing "access denied" at KMS layer after S3 validation passed
- Why separate? Least privilege; KMS is a second gate; allows you to revoke S3 access without touching KMS, or vice versa

### Question 4: What's the Difference Between Your Application Bucket and Logging Bucket Lifecycle Policies?

**What we're testing:** Cost optimization. Understanding data retention requirements. Tiered storage.

**Example answer structure:**
- Application bucket: payment history stays longer (600-day expiration) because transaction records are compliance-critical
  - 30 days Standard (active queries), 365 IA (historical lookups), 365 Glacier (rare queries, compliance hold)
- Logging bucket: shorter lifecycle (300-day expiration) because logs are operational data, not payment records
  - 30 days Standard, 100 Glacier, expire at 300
- Reasoning: data retention policy matches business risk (payment data = longer, logs = shorter); cost improves via tiering (cold storage is cheap)
- Multipart abort on both (prevents orphaned incomplete uploads from wasting storage)

### Question 5: Explain the OIDC Trust Policy Two-Condition Check

**What we're testing:** Security hardening. Preventing GitHub token misuse.

**Example answer structure:**
- Two conditions in the assume-role trust policy:
  1. `token.actions.githubusercontent.com:aud` must equal `sts.amazonaws.com` → proves the JWT token was issued FOR AWS (not for another service)
  2. `token.actions.githubusercontent.com:sub` must match `repo:oibiyemi/novapay-platform:ref:refs/heads/main` → proves token came from this specific repo + main branch
- Why two conditions? Defense-in-depth. Even if an attacker somehow got a valid GitHub JWT, they couldn't assume the role unless it was issued by GitHub for AWS AND came from this specific branch.
- Risk without second condition: if GitHub's OIDC endpoint was compromised and issued tokens for other repos, they could assume your role
- Cost: none. It's just policy logic.

### Question 6: You Mentioned Multipart Abort in the Lifecycle — Why Is That Important?

**What we're testing:** Have you thought about failure modes? Do you understand storage cost drivers?

**Example answer structure:**
- S3 allows clients to upload large files in chunks (multipart upload) for parallelism and resilience
- If the client crashes or aborts mid-upload, those chunks are orphaned on S3
- They still consume storage and cost money (can add up at scale)
- Without multipart-abort lifecycle rule, those orphaned parts sit forever
- With the rule (`abort_incomplete_multipart_upload { days_after_initiation = 7 }`), S3 auto-cleans incomplete uploads after 7 days
- Checkov flag CKV_AWS_300 specifically looks for this; it's a cost-control + storage-hygiene best practice

### Question 7: Object Lock in COMPLIANCE Mode — What Does That Mean, and Why 7 Years?

**What we're testing:** WORM (Write-Once-Read-Many) understanding. SOC 2 context. Immutability as a control.

**Example answer structure:**
- Object Lock + COMPLIANCE = Write-Once-Read-Many (WORM)
- Once an object is locked in COMPLIANCE mode, it CANNOT be deleted or overwritten, even by root user with DeleteObject permission
- Protects against ransomware: attacker can't delete historical payment records even if they compromise root keys
- 7-year retention tied to PCI DSS requirement 3.2.4 (retain cardholder data for at least one year after expiration, plus compliance hold)
- Tradeoff: can't easily delete old data if regulatory requirements change; tested before prod
- Compliance requirement, not optional

### Question 8: Your EC2 Role Uses an Inline Policy Instead of a Managed Policy — Why?

**What we're testing:** Policy reuse vs. purpose-built. When to use each pattern.

**Example answer structure:**
- Inline policy: scoped to one role, not reusable
- Managed policy: can attach to multiple roles, version-able, reusable
- For the EC2 workload: the permission set (S3 read/write + KMS decrypt/generate) is **purpose-built for this one role**
  - No other role needs this exact combination
  - Not shared across environments or multiple services
  - So inline policy is cleaner: less clutter in IAM, clear ownership
- If multiple services needed the same S3 perms, I'd extract to a managed policy
- Rule of thumb: inline for single-use, managed for multi-use or org-wide

### Question 9: Walk Me Through the GitHub Actions Workflow — Validate Job First

**What we're testing:** CI/CD design. Shift-left security. Fail-fast principle.

**Example answer structure:**
- Validate job runs on every pull request targeting main
- Steps:
  1. Checkout code
  2. Setup Terraform (version 1.2.8)
  3. `terraform init` (download providers + modules)
  4. `terraform fmt -check` (verify code is formatted; fail if not)
  5. `terraform validate` (check syntax)
  6. Checkov scan (IaC security scanning for misconfigurations)
- All of this happens BEFORE merge → shift-left security philosophy
- If any step fails, PR blocks merge and deploy job never runs (fail-fast)
- Checkov uses quiet flag (reduces noise) and allows inline suppressions with comments (creates audit trail)
- Benefit: catch problems at code-review time, not after deployment

### Question 10: How Do You Handle Checkov Suppressions? Give an Example.

**What we're testing:** Balancing security, risk, and pragmatism. Documentation discipline.

**Example answer structure:**
- Not every Checkov warning applies universally; some are false positives or justified tradeoffs
- Example: Checkov CKV_AWS_300 (multipart abort) — you added it (no suppression needed)
- Example: CMK for DynamoDB state lock — Checkov recommends it, but for dev/state metadata, AWS-owned key is acceptable
- Suppression pattern: `# checkov:skip=CKV_AWS_119: AWS-owned key acceptable for state-lock metadata (no PII/PCI). Revisit for prod.`
- Why comment? Auditors and future engineers see the decision rationale. It's not "we ignored this warning"; it's "we evaluated and rejected it for this context"
- Rule: only suppress if you can write a 1-sentence justification. If you can't explain why you're suppressing it, you probably shouldn't

---

## Part 2: Fill-in-the-Gap Questions

Complete the sentence from memory. One sentence per blank.

1. The state-bootstrap project's own state stays __________ forever because __________.

2. When EC2 calls `PutObject` on an SSE-KMS bucket, S3 calls __________ on behalf of EC2, and AWS validates that the EC2 role has __________ permission on that key.

3. The logging bucket uses __________ encryption (not KMS) because __________.

4. The OIDC trust policy has two conditions: audience must be __________, and subject must be __________.

5. If a client crashes mid-upload on S3, orphaned chunks are cleaned up after __________ days by the __________ lifecycle rule.

6. Object Lock in COMPLIANCE mode means __________.

7. The DynamoDB lock table prevents __________ by __________.

8. You grant the EC2 role `s3:GetObject` and `s3:PutObject` on the __________ (wildcard scope?), but `kms:GenerateDataKey` on the __________ (wildcard scope?).

9. The application bucket lifecycle expires payment data at __________ days, while the logging bucket expires at __________ days.

10. GitHub Actions authenticates to AWS via __________ (no stored __________) and receives a __________ credential valid for __________ minutes.

---

## Part 3: Scenario Questions

### Scenario A: "Our ransomware detection alerted on deletion of S3 objects. By the time we noticed, 200 GB of files were already deleted. How does your bucket setup help?"

**What we're testing:** Disaster recovery mindset. Have you thought through the attack?

**Best answer mentions:**
- Object Lock COMPLIANCE mode prevents deletion even if credentials are compromised
- Versioning allows rollback to previous versions before deletion
- Separate logging bucket provides audit trail of who/when deleted
- MFA Delete adds friction (requires root MFA code, not automatable)
- Combination of controls = defense-in-depth

### Scenario B: "We're deploying to production for the first time. Your dev setup costs $X/month. The CFO asks, 'Why not just turn on versioning, KMS, and multipart abort globally?' What's your answer?"

**What we're testing:** Cost sensitivity. Risk-proportionate controls. Pragmatism.

**Best answer mentions:**
- Not all buckets are equal: app bucket (payment data) = needs all controls; logs bucket = cheaper controls sufficient
- Dev vs. prod: dev can skip versioning (lower cost), prod must have it (recovery critical)
- Multipart abort is cheap (no cost, just lifecycle rule) → enable everywhere
- KMS: justified for compliance (PCI 3.7 key rotation), but mitigated by bucket_key caching (99% cost reduction)
- Bucket key unlocks KMS economics: without it, KMS would be 5x more expensive
- Answer: "Controls match risk. We're not security theater; we're compliance + cost-efficient."

### Scenario C: "A developer tries to deploy a new Lambda function to process payment files. The Lambda has `s3:GetObject` on the app bucket but no KMS permissions. The code fails with 'Access Denied.' How do you debug?"

**What we're testing:** S3→KMS relationship understanding. Debugging chops.

**Best answer mentions:**
- First check: Lambda has `s3:GetObject` permission? ✓ (checks out)
- Second check: Lambda role also needs `kms:Decrypt` on the KMS key
- The access denied is actually at the KMS layer, not the S3 layer (confusing)
- CloudTrail logs show KMS UnauthorizedOperation (not S3)
- Fix: add `kms:Decrypt` (and `kms:GenerateDataKey` if writing) to Lambda role policy
- Lesson: whenever SSE-KMS is involved, service needs BOTH S3 AND KMS permissions

### Scenario D: "Your GitHub Actions workflow is failing with 'Could not assume role with OIDC: No OpenIDConnect provider found.' What happened?"

**What we're testing:** OIDC lifecycle understanding. State management understanding.

**Best answer mentions:**
- OIDC provider was deleted (either by `terraform destroy` or manual deletion)
- The GitHub Actions role points to a non-existent provider → can't validate JWT
- Fix: re-apply OIDC module locally (`terraform apply -target=module.openidconnect`)
- Root cause: OIDC provider must exist BEFORE GitHub Actions can deploy (chicken-and-egg again)
- Prevention: OIDC module is state bootstrap; manage it separately, don't auto-destroy in CI/CD

---

## Part 4: Grading Rubric

### For Deep-Dive Questions (1–10)

**Score: 3 (Excellent)**
- Clear, structured answer with examples
- Mentions 3+ specific details (e.g., "bucket_key caching reduces KMS calls by 99%")
- Explains the "why" not just the "what"
- Ties to compliance, cost, or security rationale
- Handles follow-up questions smoothly

**Score: 2 (Good)**
- Correct answer with 1–2 specific details
- Explains reasoning
- Might miss nuance or one aspect
- No major gaps

**Score: 1 (Partial)**
- Correct core idea but vague or missing details
- Doesn't explain reasoning
- Obvious gap in understanding
- Recovers well if prompted

**Score: 0 (Missing/Wrong)**
- No answer or fundamentally wrong
- Can't recover with prompts

**Target: 20–24 points out of 30 for interview readiness.**

### For Fill-in-the-Gap (11–20)

**2 points per correct blank** (10 blanks = 20 points max)

Blanks must be specific (not just any answer that sounds reasonable). Example:
- Blank: "local" — accepted. "on the machine" — accepted. "in the repo" — rejected.

### For Scenario Questions (A–D)

**3 points per scenario** (4 × 3 = 12 points)

- 3 = mentions 3+ key points from "best answer"
- 2 = mentions 2 key points, reasoning is sound
- 1 = mentions 1 key point or reasoning is shaky
- 0 = misses the point entirely

---

## Final Scoring

**Total: 30 + 20 + 12 = 62 points**

| Score | Readiness |
|-------|-----------|
| 50–62 | **Interview-ready.** You understand the architecture, trade-offs, and can handle curveballs. |
| 40–49 | **Good foundation.** You know the concepts but need more depth on edge cases and debugging. |
| 30–39 | **Needs work.** You can describe it but can't defend the decisions or explain the "why." |
| <30 | **Not ready.** Gaps in understanding; go back to the code and rebuild memory. |

---

## How to Use This Prompt Elsewhere

**With another Claude:**
Copy everything above. Paste into a fresh Claude session. Say: "I just gave you the NovaPay interview exam. Here are my answers: [paste your answers]."

**With Gemini or other model:**
Same. The prompt is self-contained; no external knowledge needed.

**With a human interviewer:**
Use the deep-dive questions (1–10) as a study guide. Practice answering each one aloud. Record yourself. Time it.

---

## Your War Story (Practice Out Loud)

**Prompt:** "Tell me about a time you had to debug something in production. What was the issue, and how did you solve it?"

**Your answer (refined):**

"During development, I misconfigured the Terraform local backend to point to an absolute root path. This caused Terraform to lose track of resources I'd already provisioned — the S3 bucket and DynamoDB table. On the next apply, Terraform tried to recreate them and hit 409 Conflict errors.

The fix was manual: `terraform import` for each resource. I had to tell Terraform, 'Hey, this S3 bucket and DynamoDB table already exist in AWS. Add them to your state file.' One by one, I imported them back.

The lesson stuck with me: local state is fragile. One typo, one bad path, and you lose everything. Remote state with DynamoDB locking isn't optional — it's how you sleep at night. That's why I designed the state-bootstrap pattern: separate project, local backend stays local forever, and everything else uses S3 + DynamoDB locking.

It taught me not just Terraform mechanics, but the philosophy: state is critical infrastructure. Treat it like your life depends on it."

**Why this story works:**
- Problem + solution (not a ramble)
- Shows learning (connects to design decision)
- Specific details (terraform import, 409 errors, DynamoDB locking)
- Confidence (you're not defensive; you own the mistake)
- Relevance (proves you think about resilience)

---

**Done.** Print this, study it, record yourself answering. Tomorrow: VPC.
