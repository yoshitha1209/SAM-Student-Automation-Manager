# SAM Admin Backend (Firebase)

This backend is admin-driven and uses:
- Firebase Authentication (email + password)
- Cloud Firestore
- Cloud Functions (server-side authorization + bulk operations)

## Canonical user schema

Collection: `users`  
Document ID: user email (lowercase)

```json
{
  "name": "AIE-A007",
  "roles": ["student"],
  "classIds": ["23AIEA"],
  "section": "AIE-A",
  "mentorId": "M-001",
  "facultyId": "F-001"
}
```

Only these domain fields are used across system boundaries (plus server `createdAt` / `updatedAt`):
- `name`
- `roles`
- `classIds`
- `section`
- `mentorId` (optional string)
- `facultyId` (optional string)

Passwords are never stored in Firestore.

## Roles

Allowed roles:
- `student`
- `cr`
- `mentor`
- `fa`
- `admin`

Users can have multiple roles (for example `["mentor","fa"]`).

## Admin-only operations

Implemented as callable Cloud Functions in `functions/index.js`:
- `createUserByAdmin`
- `bulkCreateUsersByAdmin`
- `assignUserClassesByAdmin`
- `assignMentorToClassesByAdmin`
- `assignFaToClassByAdmin`

FA operation:
- `assignCrByFa`

All admin functions verify caller role from `users/{callerEmail}.roles`.

## Excel bulk import

Expected headers:

`name | email | password | roles | classIds | section`

`roles` and `classIds` can be comma-separated values in each cell.

Function `bulkCreateUsersByAdmin` expects:
- `excelBase64`: base64 encoded `.xlsx`

Per row it:
1. Creates/ensures Firebase Auth account.
2. Writes Firestore profile using only canonical fields.
3. Returns row-level success/failure status.

## Dashboard-role behavior

Login now routes dashboard by selected portal role (student/cr/mentor/fa/admin), not by highest role.  
This prevents CR from being forced into a student or mentor dashboard unintentionally.

## Admin app workflow (implemented)

In Admin dashboard:
- **Add User (Manual)**: opens form and calls `createUserByAdmin`
- **Bulk Upload via Excel**: file picker for `.xlsx`, uploads to `bulkCreateUsersByAdmin`
- **Assign Classes**: updates `classIds` through `assignUserClassesByAdmin`
- **Assign Faculty Advisor**: maps class to FA using `assignFaToClassByAdmin`
- **Assign Mentors**: maps mentor to multiple classes using `assignMentorToClassesByAdmin`

Each action shows success/error snackbar and runs fully on server-side callable functions.

## Deploy

1. Install function deps:
   - `cd functions`
   - `npm install`
2. Deploy:
   - `firebase deploy --only functions,firestore:rules`
