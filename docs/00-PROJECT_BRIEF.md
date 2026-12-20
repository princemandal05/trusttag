# 00. Project Brief

## One-line pitch
TrustTag is a DigiLocker for product warranties: manufacturers approve retailers, retailers issue digital warranties at the counter, and customers keep everything in one wallet with an AI assistant that explains their warranty and helps with claims.

## The problem
Paper warranty cards and bills get lost or fade. Customers cannot prove purchases, shops cannot look up past sales, and manufacturers have no shared record of who issued which warranty for which serial number. Customers also struggle to understand warranty terms when something breaks.

## Users
| Role | Client | Main jobs |
|---|---|---|
| Customer | Android mobile app | See all warranties, download PDF, renew or extend, ask questions, raise claims |
| Retailer | Windows desktop app | Get approved by manufacturers, issue warranties, look up issued warranties, offer renewal plans |
| Manufacturer | Windows desktop app | Register products, policies, plans, approve retailers, review claims |
| Admin | Windows desktop app | Verify businesses, monitor activity, review flagged records |

## Scope
In: four roles, manufacturer to retailer authorisation, warranty issuance with serial checks and QR, customer wallet, renewal and extension (test-mode payment), AI assistant, claims with agent help, automated reminders and routing, admin dashboard.
Out: real manufacturer integrations (simulated), live payments, ownership transfer on resale, deciding a claim.

## The four main modules
1. Digital Warranty Wallet and Product Registry
2. Manufacturer and Retailer Authorisation System
3. AI-Powered Warranty Claim and Support Assistant
4. Intelligent Workflow Automation and Agentic AI

## Supporting modules
5. Authentication and Role Management  6. Product Registration and Verification  7. Notifications and Reminders  8. Admin Dashboard and Analytics

## College requirements and where they are met
| Requirement | Where |
|---|---|
| Generative AI | Grounded policy Q&A (`docs/10`) |
| Prompt engineering | Versioned prompt templates with schemas (`docs/10`) |
| Agentic AI | Claim agent with a limited toolset (`docs/10`) |
| Workflow automation | Issuance, reminders, claim routing, renewals (`docs/11`) |
| Live automation workflow | Automated warranty issuance (`docs/11` section 2) |
| Explainable workflow | `workflowRuns` step trace and `explanations` records (`docs/10`, `docs/11`) |
| Own dataset | `docs/12` |

## Principles
- Trust first: every warranty shows a verification level. TrustTag never pretends to be the manufacturer.
- Fast at the counter: issuing a warranty takes under 30 seconds of shopkeeper effort.
- The AI assists and explains. People decide.
- Privacy by design: verified phone number only, minimal data, consent, deletion.
- Calm, exact, professional design. It must not look machine-made.

## Success criteria for the demo
1. A manufacturer approves a retailer. The retailer issues a warranty in under 30 seconds. The customer sees it in the wallet with a notification.
2. A duplicate serial and an unauthorised retailer are both rejected with a clear reason.
3. The customer asks a question and gets a clause-cited answer. A question outside the policy gets an honest "not covered in the policy" reply.
4. The customer raises a claim with the agent. The explanation panel shows the facts and clauses used.
5. The customer renews a warranty. The expiry date moves and history is kept.
6. All tests pass on the emulator.
