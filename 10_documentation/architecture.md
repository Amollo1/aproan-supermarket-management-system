# Architecture Overview

```mermaid
flowchart TB
    subgraph Branches
      T1[Terminal: local store + sync queue]
      T2[Terminal: local store + sync queue]
    end
    subgraph Head office
      MGT[Management and procurement tools]
    end
    T1 --> API[Sync / API layer]
    T2 --> API
    MGT --> API
    API --> DB[(Central PostgreSQL)]
    DB --> RV[Reporting views, read-only role]
    RV --> BI[Power BI and SQL analytics]
```

**Principles:** one central OLTP database; business rules enforced in the database; branch isolation via Row-Level Security; analytics through a read-only role and views; a separate warehouse only if scale demands it.
