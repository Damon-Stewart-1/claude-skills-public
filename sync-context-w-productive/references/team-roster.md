# Team Roster (Productive.io IDs)

| Person | person_id | service_id | Notes |
|--------|-----------|------------|-------|
| Damon Stewart | 540851 | 13091100 | |
| Abigail Affum | 1042062 | (not tracked) | Note: 1042062 is also the API creator_id for API-created tasks |
| Kaelene Spence | (lookup) | 13091102 | Look up via GET /api/v2/people?filter[name]=Kaelene |
| Nikki Gombar | (lookup) | 13091103 | Look up via GET /api/v2/people?filter[name]=Nikki |
| Nikko | (lookup) | (lookup) | Pinx AI work -- different from Nikki |

Default assignee is Damon unless the user specifies otherwise.

## API Notes
- Org ID: 31234
- The API token can GET, POST, PATCH, and DELETE. All four verbs are supported.
- When querying for tasks created by Claude Code via the API, filter by creator_id=1042062 (the API token user), not 540851.
