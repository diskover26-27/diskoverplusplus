# CS 165 Mini Project — 15-Minute Presentation Deck & Speaker Guide
## **Diskover++**: Database Design, Normalization, and PostgreSQL Implementation

> **Duration**: 15 minutes (strictly timed across 12 slides)  
> **Rubric Alignment**: Requirements & Background (10%) | ERD & Data Dictionary (15%) | Normalization (15%) | Implementation DDL & Constraints (20%) | Transactions & Analytics (20%) | Documentation & Presentation (20%)

---

## Time Allocation Overview

| Slide | Topic | Time | Cumulative | Rubric Criterion |
| :---: | :--- | :---: | :---: | :--- |
| 1 | Title & Team Overview | 0:30 | 0:30 | Presentation (20%) |
| 2 | Introduction & Why Diskover++ Needs a Database | 1:00 | 1:30 | Requirements & Background (10%) |
| 3 | System Functionalities & Business Constraints | 1:30 | 3:00 | Requirements & Background (10%) |
| 4 | Entity-Relationship Diagram (ERD) | 1:30 | 4:30 | ERD & Data Dictionary (15%) |
| 5 | Data Dictionary & Key Schema Decisions | 1:00 | 5:30 | ERD & Data Dictionary (15%) |
| 6 | Normalization (UNF $\to$ 1NF $\to$ 2NF $\to$ 3NF $\to$ BCNF) | 2:00 | 7:30 | Normalization (15%) |
| 7 | System Architecture & Ecosystem Position | 1:15 | 8:45 | Implementation (20%) |
| 8 | Relational Justification & Hardened DDL Constraints | 1:15 | 10:00 | Implementation (20%) |
| 9 | Live Demo 1: ACID Transactions & Constraint Guards | 2:00 | 12:00 | Transactions & Analytics (20%) |
| 10 | Live Demo 2: Analytical Queries & Campus Insights | 2:00 | 14:00 | Transactions & Analytics (20%) |
| 11 | Sample Data & Anonymization Strategy | 0:30 | 14:30 | Sample Data / Docs (20%) |
| 12 | Takeaways & Q&A Transition | 0:30 | 15:00 | Presentation (20%) |

---

## Slide 1: Title Slide *(0:30)*
**On-Slide Content**:
- **Title**: Diskover++: Relational Database Design & Implementation
- **Subtitle**: Integrating CS 191 UP Diliman Campus Map Requirements with CS 165 Database Principles
- **Tech Stack Badges**: PostgreSQL 16 • Django 5.1.6 / DRF • Vue 3 + Leaflet • Docker
- **Group Members**: *[Insert CS 191 Team Names]*

**Speaker Notes**:
- Briefly introduce the team and frame the goal: taking our CS 191 project (**Diskover++**, an interactive campus map for UP Diliman) and rigorously designing, normalizing, constraint-hardening, and querying its PostgreSQL 16 database.

---

## Slide 2: Introduction & Background *(1:00)*
**On-Slide Content**:
- **What is Diskover++?** Interactive web map & directory for UP Diliman built by UP DCS students.
  - Real dataset scale: **890 locations**, **597 subareas**, **995 photos**, **9 categories**, plus **jeepney routes** (*Ikot*, *Toki*, *Katipunan*, *PHILCOA*) and **location reviews**.
- **Why is this system needed?**
  - **493-hectare campus** with granular rooms (*CAL 309*, *EEE 126*, *SE Auditorium*) not indexed by commercial maps.
  - Eliminates fragmented, outdated college PDFs via a single curated CMS.
  - Solves real data-integrity issues found in the legacy dump (`*_before` tables had category spelling drift and fragile string joins; CS 191 reviews currently sit in browser `localStorage`).

**Speaker Notes**:
- Highlight that Diskover++ isn't a toy schema—we audited the actual 890-row UP Diliman database snapshot (`EndGame.sql`) and unified it with our new CS 191 reviews module.

---

## Slide 3: System Requirements & Business Constraints *(1:30)*
**On-Slide Content**:
- **Core Functionalities**:
  1. Search, category filter, multi-tag filter, and paginated map listing (`/locations/`).
  2. Location detail view: photos, main building, interior subareas, 150 m nearby spots, driving/walking directions.
  3. Visitor reviews & 1–5 star ratings (`ReviewForm.vue`, `ReviewList.vue`).
  4. SimpleJWT-protected Admin CMS for Locations, Subareas, Categories, Tags, Images, and Review Moderation.
- **Key Embedded Business Constraints (Database Layer)**:
  - **Valid Coordinates**: `lat BETWEEN -90 AND 90`, `lng BETWEEN -180 AND 180`
  - **Hex Route Colors**: `route_color ~ '^#[0-9A-Fa-f]{6}$'`
  - **No Self-Containment**: `subarea CHECK (sub_id <> building_id)` + `PK(sub_id)` (at most 1 parent building)
  - **Safe Referential Actions**: `location.category_id` uses `ON DELETE SET NULL`; child links/subareas/reviews use `ON DELETE CASCADE`
  - **Review Bounds & Workflow**: `rating BETWEEN 1 AND 5`, `status IN ('published', 'flagged', 'removed')`, `updated_at >= created_at`

**Speaker Notes**:
- Emphasize why constraints belong in PostgreSQL—not just Vue forms or Django serializers—so bulk loads, admin edits, and direct SQL scripts can never introduce corrupt data.

---

## Slide 4: Entity-Relationship Diagram (ERD) *(1:30)*
**Visual**: Display the Mermaid `erDiagram` from Section 3.1 of [CS165_Mini_Project_Report.md](./CS165_Mini_Project_Report.md).

**Key Points to Call Out While Pointing at the ERD**:
- **9 Normalized Entities**:
  - Core Catalog: `CATEGORY` (1:N) $\to$ `LOCATION`
  - Recursive Containment: `LOCATION` (1:0..1 / 1:0..N) via `SUBAREA`
  - Media & Taxonomy M:N Bridges: `IMAGE` $\leftrightarrow$ `IMAGE_LOCATION` $\leftrightarrow$ `LOCATION`; `TAG` $\leftrightarrow$ `TAG_LOCATION` $\leftrightarrow$ `LOCATION`
  - Auth & Community Feedback: `AUTH_USER` (1:N moderates) $\to$ `REVIEW` $\leftarrow$ (1:N receives) `LOCATION`

**Speaker Notes**:
- Walk clockwise starting from `LOCATION` as the central hub. Explicitly explain how `SUBAREA` models the recursive building-to-room relationship cleanly with `sub_id` as PK+FK and `building_id` as nullable FK.

---

## Slide 5: Data Dictionary & Key Modeling Decisions *(1:00)*
**On-Slide Content**:
- **Types & Precision**:
  - `INTEGER GENERATED BY DEFAULT AS IDENTITY` surrogate PKs across entities (immune to name renames).
  - `DOUBLE PRECISION` for WGS-84 `lat`/`lng` coordinates.
  - `SMALLINT` for `review.rating` (1–5); `TIMESTAMPTZ` for timezone-safe audit timestamps (`Asia/Manila` / UTC).
- **Notable Modeling Choices**:
  - `image` decoupled from `location` $\to$ supports multi-photo galleries (up to 6 photos/location), photo reuse, and staged unbound uploads.
  - `review` matches `ReviewForm.vue` limits verbatim (`author_name VARCHAR(80)`, `title VARCHAR(100)`, `comment VARCHAR(500)`) while adding moderation (`status`, `moderated_by`).

**Speaker Notes**:
- Point the evaluators to the complete attribute-by-attribute Data Dictionary in Section 3.2 of the Written Report covering all 9 tables and 50+ columns.

---

## Slide 6: Normalization (UNF $\to$ 1NF $\to$ 2NF $\to$ 3NF $\to$ BCNF) *(2:00)*
**On-Slide Content** *(Show concrete legacy `EndGame.sql` evidence!)*:
- **UNF (Legacy Reality)**: Single location concept + repeating `{img_url}`, `{tag}`, `{subarea}`, `{review}`.
  - *Real repo evidence*: `location_before` repeated category strings (`"College Buildings"` vs. `"Buildings"`, `"Food Service"` vs. `"Food Services"`), while `image_before` and `inside_before` joined on mutable location names!
- **1NF**: Flatten repeating groups into atomic columns with explicit primary keys (`LOCATION_IMAGE_1NF`, `LOCATION_TAG_1NF`, `SUBAREA_1NF`, `REVIEW_1NF`).
- **2NF**: Remove **partial dependencies** on composite keys:
  - `(location_id, image_id)` $\to$ extract `IMAGE(id, img_url)` + bridge `IMAGE_LOCATION`.
  - `(location_id, tag_id)` $\to$ extract `TAG(id, name)` + bridge `TAG_LOCATION`.
- **3NF**: Remove **transitive dependencies**:
  - `location_id` $\to$ `category_id` $\to$ `{name, marker, route_color}` $\Rightarrow$ extract `CATEGORY`.
  - `review_id` $\to$ `moderated_by` $\to$ `{username, email}` $\Rightarrow$ extract `AUTH_USER`.
  - Remove redundant building/room name strings from `SUBAREA`.
- **BCNF Proof**: Every determinant across all 9 tables is a candidate key (superkey).
  - *Edge case check*: Subarea `(lat, lng)` is **not** transitively determined by `building_id` because wings/libraries (e.g., *CAL Library* vs. *CAL*) have distinct entrance coordinates!

**Speaker Notes**:
- This slide directly earns the 15% Normalization rubric. Spend a full 2 minutes clearly naming partial vs. transitive dependencies and citing the real `*_before` tables from `EndGame.sql`.

---

## Slide 7: Software Architecture & Database Ecosystem Position *(1:15)*
**Visual**: Display the 3-tier Architecture Flowchart from Section 4.2 of [CS165_Mini_Project_Report.md](./CS165_Mini_Project_Report.md).

**On-Slide Content**:
- **Three-Tier Architecture**:
  - **Presentation Tier**: Vue 3 + Vuetify 4 + Pinia + Leaflet (connects externally to OpenStreetMap tiles & OSRM `:5001`).
  - **Application Tier**: Django 5.1.6 + DRF ViewSets/Serializers + SimpleJWT + Django Admin (`/super/`).
  - **Data Tier**: Dockerized **PostgreSQL 16** (`diskover-postgres`, port `5432`, persistent volume `diskover-pgdata`).
- **Direct Database Integrators**:
  1. Django ORM (`models.py`) + `psycopg2-binary` driver
  2. DRF ViewSets (`views.py`) & Serializers (`serializers.py`)
  3. Django Auth & `rest_framework_simplejwt.token_blacklist`
  4. Django Admin (`/super/`)
  5. Seed/Migration CLI (`scripts/seed-db.sh`, `manage.py migrate`)

**Speaker Notes**:
- Clearly distinguish **direct** DB integrations (Django ORM, Auth/JWT, Admin, CLI) from **indirect** HTTP consumers (Vue 3 SPA via Axios, Leaflet, OSRM).

---

## Slide 8: Relational Model Justification & Hardened DDL *(1:15)*
**On-Slide Content**:
- **Why Relational (PostgreSQL 16)?**
  - Structured catalog + strict hierarchical (`subarea`) & M:N (`tag_location`, `image_location`) integrity + ACID multi-table admin updates.
  - **Why migrate `reviews.ts` out of `localStorage`?** Browser `localStorage` is per-device, non-relational, unmoderatable, and invisible to analytics.
  - **Why keep OSM/OSRM external?** Specialized map tiling and road-graph routing; PostgreSQL retains an easy upgrade path to **PostGIS**.
- **6 Schema Hardening Upgrades Over Legacy `EndGame.sql`**:
  1. Added `ON DELETE SET NULL` on `location.category_id` FK.
  2. Added `NOT NULL` + `UNIQUE(image_id, location_id)` on `image_location`.
  3. Added `CHECK (sub_id <> building_id)` on `subarea`.
  4. Added WGS-84 coordinate & hex color `CHECK` constraints + non-blank guards.
  5. Added `UNIQUE` on `category.name`, `tag.name`, `image.img_url`.
  6. Created `review` table + 11 targeted B-Tree / `varchar_pattern_ops` / composite indexes.

**Speaker Notes**:
- Show a quick terminal glance at `cs165/sql/01_schema_ddl.sql` to emphasize clean naming conventions (`pk_*`, `fk_*`, `uq_*`, `ck_*`, `idx_*`).

---

## Slide 9: Live Demo Part 1 — ACID Transactions (`03_transactions.sql`) *(2:00)*
**Live Terminal Command**:
```bash
pnpm db:up
bash cs165/sql/run_postgres.sh
```
**Walk Through 4 Highlights Live**:
1. **TX1 (`INSERT`)**: Atomically provision *AECH / DCS* (`id=900`) + interior room *DCS Lecture Room 304* (`id=901`) + `subarea` + 3 `tag_location` rows + 2 `image` & `image_location` rows inside one `BEGIN ... COMMIT`.
2. **TX3 (`UPDATE`)**: Repair the real unassigned `CHE Room E` (`sub_id=48`, previously `building_id=NULL`) to `CHE Gusali 2` (`id=2`) and atomically swap *Palma Hall*'s tags.
3. **TX5 (`DELETE`)**: Demonstrate **`ON DELETE SET NULL`** when deleting temporary Category `99` (preserving child locations) vs. **`ON DELETE CASCADE`** when deleting temporary Location `990` (0 orphan rows left in `subarea`, `image_location`, `tag_location`, `review`).
4. **TX6 (`ROLLBACK`)**: Show all 5 `[PASS]` notices as PostgreSQL rejects `rating=6`, `lat=95.5`, self-referencing `subarea(1,1)`, non-hex color `'maroon'`, and duplicate `(tag_id, location_id)`.

**Speaker Notes**:
- Point out TX6 explicitly during the demo—professors love seeing constraints actively reject bad writes live!

---

## Slide 10: Live Demo Part 2 — Analytical Queries (`04_analytical_queries.sql`) *(2:00)*
**Highlight 4 High-Impact Queries & Verified Results**:
1. **AQ1 — Category Coverage Gaps**: Surfaces `Entrances/Exits` (0%) and `Offices/Facilities` (0%) as unpopulated gaps matching `EndGame.sql`.
2. **AQ3 — Review Leaderboard (`CTE` + `RANK() OVER PARTITION BY`)**: Ranks *Area 2* (4.67★) and *CAL* (4.67★) #1 in Food Services & Buildings while excluding flagged spam.
3. **AQ4 — SQL Haversine Proximity (150 m around CAL)**: Moves Python serializer loop into SQL $\to$ *CAL Jeepney Stop* (68.3 m), *CAL Parking Lot 1* (78.8 m), *ASCAL Food Kiosks* (130.6 m).
4. **AQ5 & AQ7 — Media Audit & 300 m Amenity Readiness**: Flags 2 photo-less locations (*LAW 203*, *Oblation Statue*) & 2 unbound staged photos (`math_parking_1.JPG`, `nismed_cafeteria.JPG`), and ranks *Palma Hall* #1 (6 nearby amenities within 300 m).

**Speaker Notes**:
- Emphasize the SQL techniques used across AQ1–AQ8: `LEFT JOIN` anti-joins, CTEs, `DENSE_RANK()`/`RANK()` window functions, `FILTER (WHERE ...)`, `STRING_AGG`, timezone-aware `TO_CHAR`, and geospatial Haversine math.

---

## Slide 11: Sample Data & Anonymization *(0:30)*
**On-Slide Content**:
- Grounded in UP Diliman's authentic **890-location** `backend/EndGame.sql` snapshot.
- Curated reproducible seed (`cs165/sql/02_sample_data.sql`):
  - **9** categories | **37** UP Diliman locations | **12** subareas | **46** images | **6** tags | **19** reviews | **3** anonymized admins.
- **Anonymization**: Real admin emails & PBKDF2 password hashes replaced with synthetic placeholders (`admin_lead`, `map_curator`, `review_mod`); reviewer identities use first-name/alias strings matching `ReviewForm.vue`.

**Speaker Notes**:
- Briefly note that the seed intentionally retains real-world anomalies (*CHE Room E* unassigned subarea, 2 unbound images, 2 empty categories, 1 flagged review) so every audit query and repair transaction demonstrates genuine value.

---

## Slide 12: Summary & Anticipated Q&A *(0:30)*
**On-Slide Content**:
- **Delivered**:
  - 3NF/BCNF relational schema across 9 tables with full PK/FK/UNIQUE/CHECK/NOT NULL constraints.
  - Unified CS 191 Location Reviews into PostgreSQL (`review` + moderation audit).
  - Reproducible SQL scripts (`01_schema_ddl.sql` $\to$ `04_analytical_queries.sql`) + verified outputs.
- **Future Enhancements**: Django `Review` model & REST endpoints replacing `localStorage`; **PostGIS** `GEOGRAPHY` point column + GiST index for sub-millisecond campus-wide spatial queries.

---

## Prepared Q&A Cheat Sheet (For Team Reference)

1. **Q: Why is storing `(lat, lng)` on a room subarea NOT a 3NF violation?**
   - *A*: Because `building_id` does **not** functionally determine `(lat, lng)`. Distinct subareas inside the same complex can have separate wing/entrance coordinates (e.g., *CAL Library* is at `(14.6527004, 121.0670010)` vs. *CAL* main building at `(14.6526833, 121.0673830)`; male vs. female *Palma Hall* CRs are in opposite wings).
2. **Q: Why use a separate `subarea` table instead of a nullable `parent_building_id` column directly on `location`?**
   - *A*: Two reasons: (1) it avoids sparse `NULL` columns on standalone locations (buildings, parking lots, jeepney stops, food hubs, landmarks) and cleanly models `Subarea` as a 1:1 specialization/association table matching Django's `OneToOneField(primary_key=True)` in `models.py`; (2) it supports staging an unassigned subarea (`building_id IS NULL`) while distinguishing it from standalone top-level buildings.
3. **Q: Why do `image_location` and `tag_location` have a surrogate `id` PK if `(image_id, location_id)` and `(tag_id, location_id)` are already unique?**
   - *A*: Django ORM's `ManyToManyField` requires a single-column surrogate `id` primary key on join tables, while our added `UNIQUE (image_id, location_id)` and `UNIQUE (tag_id, location_id)` constraints still enforce mathematical set uniqueness and preserve BCNF.
4. **Q: How would you optimize AQ4 / AQ7 Haversine queries if the dataset scaled from 890 to 100,000+ locations?**
   - *A*: First, apply a bounding-box pre-filter (`WHERE lat BETWEEN o.lat - 0.002 AND o.lat + 0.002 AND lng BETWEEN ...`) leveraging `idx_location_lat_lng`; second, enable the **PostGIS** extension and index a `GEOGRAPHY(Point, 4326)` column with a **GiST** spatial index using `ST_DWithin()`.
5. **Q: What happens in the database if an admin deletes a Category vs. deletes a Location?**
   - *A*: Deleting a `category` triggers `ON DELETE SET NULL` on `location.category_id` so valuable UP Diliman location records are never accidentally lost; deleting a `location` triggers `ON DELETE CASCADE` on `subarea`, `image_location`, `tag_location`, and `review` so no orphaned child rows remain.
