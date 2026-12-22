# Smart Dhalao System — MCD Administration & Driver Recruitment Portal

A web-based administration portal developed during the **CRDT, IIT Delhi internship project**, in collaboration with the **Municipal Corporation of Delhi (MCD)**. It complements the Smart Dhalao driver mobile application by digitising driver onboarding, application review and approval.

## Key features

- **Driver registration:** multi-step, English/Hindi application form with personal, licence, vehicle and document details.
- **Officer dashboard:** application statistics, recent submissions and registered driver count.
- **Application management:** searchable application list, status filters, detailed review and real-time list updates.
- **Approval and rejection:** officer review, rejection remarks and driver account provisioning through a Supabase Edge Function.
- **Shared backend:** driver accounts and recruitment records integrate with the PostgreSQL database used by the companion app.

## Workflow

1. An applicant submits the recruitment form and supporting documents.
2. An officer signs in, reviews the application and approves or rejects it.
3. On approval, the backend creates the driver's authentication account, links the driver record and issues login credentials.
4. The approved driver can use the companion mobile app for waste collection assignments.

The portal focuses on recruitment and application administration; the driver app handles GPS-based allocation, notifications, navigation, collection proofs and trip history.

## Technology stack

| Layer | Technology |
| --- | --- |
| Frontend | React, JavaScript, Vite, React Router, CSS, Lucide |
| Backend | Supabase Auth, Edge Functions, Storage and Realtime |
| Database | PostgreSQL, SQL functions, Row Level Security |
| Deployment | Vercel, GitHub |

## Getting started

**Prerequisites:** Node.js 22.12+ (or compatible newer LTS), npm, and a separate Supabase development project with the companion system's database schema.

```bash
git clone https://github.com/mahisharma02/SUDS_portal.git
cd SUDS_portal
npm ci
```

Create a local `.env.local` file with your development project's credentials:

```env
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-publishable-or-anon-key
```

Never place a service-role key in a frontend environment variable. The database and Edge Function must be configured separately; the frontend alone is not a complete backend. Do not run the legacy recruitment SQL in a live project without reviewing the security hardening changes.

Start the development server with `npm run dev` and open the URL printed in the terminal.

| Route | Purpose |
| --- | --- |
| `/apply` | Public driver application |
| `/login` | Officer sign-in |
| `/dashboard` | Recruitment overview |
| `/applications` | Application list |
| `/applications/:id` | Application review |

Officer credentials are provisioned privately by an administrator. No live officer credentials or real applicant data should be shared.

## Build & deployment

```bash
npm run lint
npm run build
npm run preview
```

Vercel: select Vite, configure the two frontend environment variables, use `npm run build` and publish `dist`. The included `vercel.json` handles client-side routing.

## Companion application

- [Smart Dhalao Driver App — source code](https://github.com/mahisharma02/Smart-Dhalao-Driver-App-SUDS-)
- [Driver app demo](https://smart-dhalao-driver-app-suds.vercel.app/demo)

## Security and project status

Academic internship project; not a claim of official municipal production readiness. Use a separate development backend and synthetic applicant data. Production use requires a verified security review, deployment of the appropriate backend policies, and end-to-end testing. Never publish real applicant data, identity documents or officer credentials.

## Acknowledgements

Centre for Rural Development and Technology (CRDT), IIT Delhi, and the Municipal Corporation of Delhi (MCD), for the project context and guidance.

