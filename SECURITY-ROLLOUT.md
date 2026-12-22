# Security rollout — staging candidate (not deployed)

Do not run against the shared production database without a verified backup and owner approval.

1. Retire any previously deployed development-only endpoints, rotate development credentials, review auth and storage logs, and restrict administrative access during the rollout. Confirm all deployed functions are accounted for.
2. Create a separate staging Supabase project, with the companion app schema and synthetic records. Configure the portal environment variables to use staging only.
3. From the trusted administrator console, provision a verified officer with server-managed app_metadata.role = officer; do not promote users based on self-editable user_metadata. Refresh the officer session.
4. Apply the legacy schema only to a clean staging project if necessary, then the hardening migration. Deploy approve-driver and retire debug-auth. Do not publish a Vercel preview using production keys.
5. Test unauthenticated and driver access denial for application reads, document downloads and approval/rejection; officer signed document access; public pending submission; rejected and approved transition; duplicate and simultaneous approvals; failure reconciliation; new driver login with offline availability; dashboard counts above 100; realtime updates. Confirm companion app assignment behavior and historical records are unaffected.
6. Review and resolve all failures before coordinating the production migration and frontend deployment. Any account creation with an ambiguous approval result must be reconciled by an administrator; no existing driver account is automatically deleted.
7. Remaining limitations: public application uploads need rate limiting/abuse prevention, a retention policy and orphan-file cleanup; no real document or credentials should be used for demonstration. Existing public document URLs can have cached copies, and access history needs separate review.

## Verification performed
- Original frontend build: passed.
- Modified frontend build: passed against matching installed dependency versions.
- Officer-role unit test: passed (trusted app metadata required).
- Lint: no errors; two Fast Refresh warnings.
- Read-only backend configuration inspection: completed.
- Staging SQL execution, Edge Function invocation, browser workflows and production deployment: NOT executed.
