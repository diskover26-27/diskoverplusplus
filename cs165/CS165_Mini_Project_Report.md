# CS 165 Mini Project: Final Report
## Relational Database Design, Normalization, and Implementation for **Diskover++** (UP Diliman Campus Map)

| Field | Details |
| :--- | :--- |
| **Course** | CS 165 — Database Systems (Integrated with CS 191 Software Engineering Project) |
| **Project Name** | **Diskover++** — Interactive Campus Map, Directory, and Review System for UP Diliman |
| **Repository** | `diskoverplusplus` (Django 5.1.6 + DRF + Vue 3 + Leaflet + PostgreSQL 16) |
| **Target DBMS** | PostgreSQL 16 (Dockerized via `docker-compose.yml`) |
| **SQL Implementation Files** | `cs165/sql/01_schema_ddl.sql`, `02_sample_data.sql`, `03_transactions.sql`, `04_analytical_queries.sql` |

---

## 1. Introduction & Background

### 1.1 Project Overview
**Diskover++** is a web-based interactive campus map, geospatial directory, and wayfinding platform built by students of the Department of Computer Science at the University of the Philippines Diliman (UP Diliman) for CS 191. The platform enables students, faculty, staff, and campus visitors to search and filter UP Diliman locations by keyword, category, and descriptive tags; inspect building histories, photo galleries, interior subareas (classrooms, libraries, laboratories, and comfort rooms), and nearby points of interest within 150 meters; generate walking and driving turn-by-turn directions; visualize UP Diliman jeepney routes (*Ikot*, *Toki*, *Katipunan*, and *PHILCOA/Pantranco/SM North EDSA*); and read or submit location reviews and star ratings.

On the administrative side, Diskover++ provides a JWT-authenticated content management interface and Django Admin console (`/super/`) where authorized curators can create, update, and delete campus locations, manage categories and tags, maintain building-to-subarea hierarchies, upload or bind location photos, and moderate visitor reviews.

### 1.2 Justification: Why the System Is Needed
1. **Campus Scale & Spatial Complexity**: UP Diliman spans roughly 493 hectares and encompasses over a hundred academic buildings, hundreds of individually numbered classrooms and laboratories (890 mapped locations and 597 subareas in the existing Diskover++ snapshot), specialized dining hubs (*Area 2*, *CASAA*, *ASCAL*), parking lots, comfort rooms, and multi-loop jeepney routes. General-purpose commercial maps (such as Google Maps) rarely index specific interior rooms (e.g., *CAL 309*, *EEE 126*, *SE Auditorium*), wing-specific comfort rooms, or campus-specific jeepney drop-off nuances.
2. **Elimination of Stale & Fragmented Campus Information**: Historically, room locations and building guides have been scattered across static PDFs, college websites, and word-of-mouth posts that rapidly go out of date whenever rooms are renovated, relocated, or renamed. A centralized relational database paired with an authenticated admin CMS guarantees a single source of truth.
3. **Database Integrity & Normalization Needs**: Inspecting the repository's historical database snapshot (`backend/EndGame.sql`) reveals legacy unnormalized tables (`location_before`, `image_before`, `inside_before`, `administrator_before`) that suffered from repeating category strings (e.g., `"College Buildings"` vs. `"Buildings"` and `"Food Service"` vs. `"Food Services"`), natural-key string joins susceptible to broken references on renames, missing database-level `CHECK` and `UNIQUE` constraints, and an unlinked client-side `localStorage` stub (`frontend/src/services/reviews.ts`) for the newly introduced CS 191 location reviews module.
4. **Operational & Analytical Value**: Moving all core campus catalog entities and visitor reviews into a properly normalized (3NF/BCNF), constraint-hardened PostgreSQL database enables ACID-safe administrative updates and structured campus analytics—such as identifying unmapped categories, auditing photo coverage gaps, ranking building amenity accessibility, and monitoring visitor satisfaction across campus.

---

## 2. System Requirements

### 2.1 Main System Functionalities

| Functional Module | Core Capabilities Supported | Primary Database Tables Involved |
| :--- | :--- | :--- |
| **1. Campus Directory & Search** | Keyword search (`icontains`), category filtering, multi-tag filtering (`AND` semantics), sorting, and paginated browsing (`GET /diskover_api/locations/`). | `location`, `category`, `tag`, `tag_location`, `image`, `image_location` |
| **2. Location Detail & Wayfinding** | Retrieve full location metadata, gallery images, parent main building, interior subareas grouped by category, and nearby non-room locations within 150 m (`GET /diskover_api/locations/<id>/`), feeding Leaflet + OSRM driving/walking routes. | `location`, `category`, `subarea`, `image`, `image_location`, `tag`, `tag_location` |
| **3. Visitor Reviews & Ratings** | Display published reviews, star rating summaries, and review counts per location; submit new 1–5 star reviews with author name, optional title, and comment (`ReviewForm.vue`, `ReviewList.vue`). | `review`, `location`, `auth_user` (moderation) |
| **4. Admin Location & Hierarchy CRUD** | Authenticated creation, partial update, and deletion of locations, atomic tag replacement, and building-to-subarea assignment (`POST/PATCH/DELETE /diskover_api/admin/locations/`). | `location`, `subarea`, `tag_location`, `auth_user` |
| **5. Media Asset Library Management** | Upload standalone (unbound) images, bind/unbind existing or new images to one or more locations, and delete image records and static files (`/diskover_api/admin/images/`, `/diskover_api/admin/locations/images/`). | `image`, `image_location`, `location` |
| **6. Taxonomy & Moderation Administration** | Manage location categories (including marker icons and route colors), manage cross-cutting tags, authenticate admins via SimpleJWT (`/diskover_api/token/`), and moderate flagged reviews. | `category`, `tag`, `auth_user`, `review` |

### 2.2 Business Constraints Embedded in the Database Design

To ensure integrity regardless of whether data enters through Django REST endpoints, Django Admin, bulk seed scripts, or direct SQL maintenance, the following business rules are enforced directly inside PostgreSQL:

| ID | Business Constraint | Database Enforcement Mechanism |
| :--- | :--- | :--- |
| **BC-01** | Every entity instance must be uniquely and immutably identifiable independent of display names that may change over time. | Surrogate `PRIMARY KEY (id)` (`GENERATED BY DEFAULT AS IDENTITY`) on `category`, `location`, `image`, `tag`, `image_location`, `tag_location`, `auth_user`, `review`; `PRIMARY KEY (sub_id)` on `subarea`. |
| **BC-02** | Category names, category URL slugs, location URL slugs, tag names, image file paths, and admin usernames must not be duplicated. | `UNIQUE` constraints: `uq_category_name`, `uq_category_url`, `uq_location_url`, `uq_tag_name`, `uq_image_img_url`, `uq_auth_user_username`. |
| **BC-03** | Required descriptive identifiers (category name, location name, tag name, image URL, admin username, review author, review comment) must not be null or whitespace-only. | `NOT NULL` + `CHECK (BTRIM(col) <> '')` constraints on each required string attribute. |
| **BC-04** | Every campus location must store valid WGS-84 geographic coordinates so Leaflet markers and Haversine calculations remain well-defined. | `lat DOUBLE PRECISION NOT NULL CHECK (lat BETWEEN -90.0 AND 90.0)` and `lng DOUBLE PRECISION NOT NULL CHECK (lng BETWEEN -180.0 AND 180.0)`. |
| **BC-05** | Category route colors must conform to 6-digit hexadecimal CSS color notation (e.g., `#1E90FF`, `#7B1113`) when provided. | `CHECK (route_color IS NULL OR route_color ~ '^#[0-9A-Fa-f]{6}$')`. |
| **BC-06** | A subarea (e.g., a room or interior comfort room) can belong to at most one parent building, and a location can never be a subarea of itself. | `PRIMARY KEY (sub_id)` guarantees at most one parent building per subarea; `CHECK (building_id IS NULL OR sub_id <> building_id)` prevents self-containment. |
| **BC-07** | Deleting a category must **not** destroy existing campus locations; affected locations remain searchable as uncategorized (`category_id = NULL`). | `FOREIGN KEY (category_id) REFERENCES category(id) ON UPDATE CASCADE ON DELETE SET NULL`. |
| **BC-08** | Deleting a location must automatically remove its subarea containment rows, image/tag links, and reviews to prevent orphaned records. | `ON DELETE CASCADE` on `subarea(sub_id)`, `subarea(building_id)`, `image_location(location_id)`, `tag_location(location_id)`, and `review(location_id)`. |
| **BC-09** | Deleting an image or tag must remove its associative links without deleting the associated campus locations; duplicate `(image, location)` or `(tag, location)` links are forbidden. | `ON DELETE CASCADE` on `image_location(image_id)` and `tag_location(tag_id)` + composite `UNIQUE (image_id, location_id)` and `UNIQUE (tag_id, location_id)`. |
| **BC-10** | Visitor review ratings must be integers from 1 to 5 stars, comments capped at 500 characters, author names capped at 80 characters, and titles capped at 100 characters (matching `ReviewForm.vue`). | `rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5)`, `VARCHAR(80)`, `VARCHAR(100)`, `VARCHAR(500)`. |
| **BC-11** | Review lifecycle status is restricted to a controlled workflow (`published`, `flagged`, `removed`), timestamps must be monotonic, and deleting a moderator account must preserve the review record. | `CHECK (status IN ('published', 'flagged', 'removed'))`, `CHECK (updated_at >= created_at)`, and `FOREIGN KEY (moderated_by) REFERENCES auth_user(id) ON DELETE SET NULL`. |
| **BC-12** | Administrator email addresses, when non-empty, must contain a valid `@` local/domain separator. | `CHECK (email = '' OR POSITION('@' IN email) > 1)`. |

---

## 3. Database Design

### 3.1 Entity-Relationship Diagram (ERD)

The ERD below represents the complete normalized relational schema for Diskover++, including the 7 core spatial/catalog tables from `backend/diskover_api/models.py`, the Django administrator entity (`AUTH_USER`), and the relational `REVIEW` entity supporting the CS 191 reviews module.

```mermaid
erDiagram
    CATEGORY {
        int id PK
        varchar_50 name UK "NOT NULL"
        varchar_260 image
        varchar_50 url UK
        varchar_260 marker
        varchar_260 route_marker
        varchar_7 route_color "CHECK hex"
    }

    LOCATION {
        int id PK
        varchar_100 name "NOT NULL"
        text description
        text more_info
        double lat "NOT NULL, -90..90"
        double lng "NOT NULL, -180..180"
        varchar_100 url UK
        int category_id FK "ON DELETE SET NULL"
    }

    SUBAREA {
        int sub_id PK, FK "1:1 to child LOCATION"
        int building_id FK "N:1 to parent LOCATION"
    }

    IMAGE {
        int id PK
        varchar_260 img_url UK "NOT NULL"
    }

    IMAGE_LOCATION {
        int id PK
        int image_id FK, UK "NOT NULL, ON DELETE CASCADE"
        int location_id FK, UK "NOT NULL, ON DELETE CASCADE"
    }

    TAG {
        int id PK
        varchar_30 name UK "NOT NULL"
    }

    TAG_LOCATION {
        int id PK
        int tag_id FK, UK "NOT NULL, ON DELETE CASCADE"
        int location_id FK, UK "NOT NULL, ON DELETE CASCADE"
    }

    AUTH_USER {
        int id PK
        varchar_150 username UK "NOT NULL"
        varchar_128 password "NOT NULL"
        varchar_150 first_name "NOT NULL"
        varchar_150 last_name "NOT NULL"
        varchar_254 email "NOT NULL"
        boolean is_superuser "NOT NULL"
        boolean is_staff "NOT NULL"
        boolean is_active "NOT NULL"
        timestamptz date_joined "NOT NULL"
        timestamptz last_login
    }

    REVIEW {
        int id PK
        int location_id FK "NOT NULL, ON DELETE CASCADE"
        varchar_80 author_name "NOT NULL"
        smallint rating "NOT NULL, 1..5"
        varchar_100 title
        varchar_500 comment "NOT NULL"
        varchar_20 status "NOT NULL, default published"
        int moderated_by FK "ON DELETE SET NULL"
        timestamptz created_at "NOT NULL"
        timestamptz updated_at "NOT NULL"
    }

    CATEGORY ||--o{ LOCATION : "classifies"
    LOCATION ||--o| SUBAREA : "is_subarea_of"
    LOCATION ||--o{ SUBAREA : "contains_subarea"
    IMAGE ||--o{ IMAGE_LOCATION : "referenced_in"
    LOCATION ||--o{ IMAGE_LOCATION : "depicted_by"
    TAG ||--o{ TAG_LOCATION : "applied_in"
    LOCATION ||--o{ TAG_LOCATION : "labeled_with"
    LOCATION ||--o{ REVIEW : "receives"
    AUTH_USER ||--o{ REVIEW : "moderates"
```

#### Relationship & Cardinality Summary

| Relationship | Entities | Cardinality & Participation | Design Rationale |
| :--- | :--- | :--- | :--- |
| **Classifies** | `CATEGORY` — `LOCATION` | `1 : N` (Category optional for Location; Location optional for Category) | A category (e.g., *Rooms*, *Buildings*) groups zero or more locations; newly provisioned categories (*Entrances/Exits*, *Offices/Facilities*) may start with 0 locations, and deleting a category sets `location.category_id = NULL`. |
| **Hierarchical Containment** | `LOCATION` — `SUBAREA` — `LOCATION` | `1 : 0..1` on `sub_id`; `1 : 0..N` on `building_id` | Recursive containment modeled cleanly as a dedicated table (`subarea`) rather than a nullable `parent_id` column on `location`, matching Django's `Subarea` model (`OneToOneField` PK on `sub`, `ForeignKey` on `building`) while allowing unassigned subareas (`building_id IS NULL`) during staging and preventing self-loops via `CHECK (sub_id <> building_id)`. |
| **Media Association** | `IMAGE` — `IMAGE_LOCATION` — `LOCATION` | `M : N` resolved into two `1 : N` relationships | Allows a location to display a multi-photo gallery (e.g., *Area 2* has 3 photos, *Malcolm Hall CR* has 6), allows photo reuse across locations, and lets admins upload staged/unbound photos before binding them. |
| **Tagging** | `TAG` — `TAG_LOCATION` — `LOCATION` | `M : N` resolved into two `1 : N` relationships | Enables cross-cutting multi-label filtering (e.g., *CAL* tagged with both *College Buildings* and *Academic Oval*) without duplicating tag names. |
| **Visitor Feedback** | `LOCATION` — `REVIEW` | `1 : N` (Mandatory Location for Review; Optional Reviews for Location) | Each review belongs to exactly one existing UP Diliman location; locations may initially have zero reviews. |
| **Review Moderation** | `AUTH_USER` — `REVIEW` | `1 : N` (Optional Moderator for Review; Optional Reviews for Admin) | Tracks which authenticated staff member flagged or removed a review without requiring moderation for normal published reviews. |

---

### 3.2 Data Dictionary

#### Table 1: `category`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_category`) | Surrogate unique identifier for the category. |
| `name` | `VARCHAR(50)` | NO | — | `UNIQUE`, `CHECK (BTRIM(name) <> '')` | Human-readable category name (e.g., `Buildings`, `Rooms`, `Food Services`). |
| `image` | `VARCHAR(260)` | YES | `NULL` | — | Filename of the homepage category card thumbnail (e.g., `college.jpg`). |
| `url` | `VARCHAR(50)` | YES | `NULL` | `UNIQUE` | URL-friendly slug used for category browsing routes (e.g., `college-buildings`). |
| `marker` | `VARCHAR(260)` | YES | `NULL` | — | Leaflet map pin icon filename (e.g., `schoolIcon.png`). |
| `route_marker` | `VARCHAR(260)` | YES | `NULL` | — | Leaflet destination pin icon filename used during active routing. |
| `route_color` | `VARCHAR(7)` | YES | `NULL` | `CHECK (~ '^#[0-9A-Fa-f]{6}$')` | Hex color code rendered on OSRM route polylines (e.g., `#1E90FF`, `#B22222`). |

#### Table 2: `location`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_location`) | Surrogate unique identifier for the campus location. |
| `name` | `VARCHAR(100)` | NO | — | `CHECK (BTRIM(name) <> '')`, Indexed | Official or common name of the UP Diliman location (e.g., `College of Arts and Letters (CAL)`). |
| `description` | `TEXT` | YES | `NULL` | — | Primary narrative description shown in the map detail panel (history, capacity, amenities). |
| `more_info` | `TEXT` | YES | `NULL` | — | Supplemental wayfinding notes (nearby streets, floor level, jeepney drop-off instructions). |
| `lat` | `DOUBLE PRECISION` | NO | — | `CHECK (lat BETWEEN -90.0 AND 90.0)`, Indexed | WGS-84 geographic latitude in decimal degrees (UP Diliman spans ~14.647–14.662). |
| `lng` | `DOUBLE PRECISION` | NO | — | `CHECK (lng BETWEEN -180.0 AND 180.0)`, Indexed | WGS-84 geographic longitude in decimal degrees (UP Diliman spans ~121.058–121.074). |
| `url` | `VARCHAR(100)` | YES | `NULL` | `UNIQUE` | URL-friendly location slug (e.g., `college-of-arts-and-letters`). |
| `category_id` | `INTEGER` | YES | `NULL` | `FK -> category(id)` (`ON DELETE SET NULL`), Indexed | Foreign key referencing the location's primary category. |

#### Table 3: `subarea`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `sub_id` | `INTEGER` | NO | — | `PK`, `FK -> location(id)` (`ON DELETE CASCADE`) | References the interior subarea location (e.g., a room or interior comfort room). Primary key guarantees at most one parent building per subarea. |
| `building_id` | `INTEGER` | YES | `NULL` | `FK -> location(id)` (`ON DELETE CASCADE`), `CHECK (sub_id <> building_id)`, Indexed | References the enclosing parent building location; nullable during staging or before reassignment. |

#### Table 4: `image`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_image`) | Surrogate unique identifier for an uploaded photo asset. |
| `img_url` | `VARCHAR(260)` | NO | — | `UNIQUE`, `CHECK (BTRIM(img_url) <> '')` | Stored filename relative to `/static/images/locations/` (e.g., `area_2_1.jpg`). |

#### Table 5: `image_location`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_image_location`) | Surrogate primary key (matches Django's auto-generated M2M join table structure). |
| `image_id` | `INTEGER` | NO | — | `FK -> image(id)` (`ON DELETE CASCADE`), `UNIQUE(image_id, location_id)`, Indexed | Foreign key to the photo asset in `image`. |
| `location_id` | `INTEGER` | NO | — | `FK -> location(id)` (`ON DELETE CASCADE`), `UNIQUE(image_id, location_id)`, Indexed | Foreign key to the depicted campus location in `location`. |

#### Table 6: `tag`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_tag`) | Surrogate unique identifier for a cross-cutting tag. |
| `name` | `VARCHAR(30)` | NO | — | `UNIQUE`, `CHECK (BTRIM(name) <> '')` | Short descriptive label used for filtering (e.g., `College Buildings`, `Academic Oval`). |

#### Table 7: `tag_location`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_tag_location`) | Surrogate primary key (matches Django's M2M join table structure). |
| `tag_id` | `INTEGER` | NO | — | `FK -> tag(id)` (`ON DELETE CASCADE`), `UNIQUE(tag_id, location_id)`, Indexed | Foreign key referencing the applied tag. |
| `location_id` | `INTEGER` | NO | — | `FK -> location(id)` (`ON DELETE CASCADE`), `UNIQUE(tag_id, location_id)`, Indexed | Foreign key referencing the tagged campus location. |

#### Table 8: `auth_user`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_auth_user`) | Surrogate unique identifier for an administrator account. |
| `username` | `VARCHAR(150)` | NO | — | `UNIQUE`, `CHECK (BTRIM(username) <> '')` | Unique login username used for SimpleJWT `/diskover_api/token/` and Django Admin `/super/`. |
| `password` | `VARCHAR(128)` | NO | — | `NOT NULL` | Salted PBKDF2-SHA256 password hash managed by Django's authentication subsystem. |
| `first_name` | `VARCHAR(150)` | NO | `''` | `NOT NULL` | Administrator's given name. |
| `last_name` | `VARCHAR(150)` | NO | `''` | `NOT NULL` | Administrator's family name. |
| `email` | `VARCHAR(254)` | NO | `''` | `CHECK (email = '' OR POSITION('@' IN email) > 1)` | Administrative contact email address. |
| `is_superuser` | `BOOLEAN` | NO | `FALSE` | `NOT NULL` | Grants unrestricted administrative permissions across all tables. |
| `is_staff` | `BOOLEAN` | NO | `FALSE` | `NOT NULL` | Controls access to the Django Admin interface (`/super/`). |
| `is_active` | `BOOLEAN` | NO | `TRUE` | `NOT NULL` | Soft-disable flag allowing account revocation without breaking moderation audit history. |
| `date_joined` | `TIMESTAMPTZ` | NO | `CURRENT_TIMESTAMP` | `NOT NULL` | Account creation timestamp with timezone. |
| `last_login` | `TIMESTAMPTZ` | YES | `NULL` | — | Timestamp of the most recent authenticated login. |

#### Table 9: `review`
| Attribute Name | Data Type | Nullable | Default | Key / Constraints | Description |
| :--- | :--- | :---: | :--- | :--- | :--- |
| `id` | `INTEGER` | NO | Identity | `PK` (`pk_review`) | Surrogate unique identifier for a visitor review. |
| `location_id` | `INTEGER` | NO | — | `FK -> location(id)` (`ON DELETE CASCADE`), Indexed | Campus location being reviewed. |
| `author_name` | `VARCHAR(80)` | NO | — | `CHECK (BTRIM(author_name) <> '')` | Display name or alias entered by the reviewer (matches `maxlength="80"` in `ReviewForm.vue`). |
| `rating` | `SMALLINT` | NO | — | `CHECK (rating BETWEEN 1 AND 5)` | Integer star rating from 1 (lowest) to 5 (highest). |
| `title` | `VARCHAR(100)` | YES | `NULL` | — | Optional short review headline (matches `maxlength="100"` in `ReviewForm.vue`). |
| `comment` | `VARCHAR(500)` | NO | — | `CHECK (BTRIM(comment) <> '')` | Required review body text (matches `maxlength="500"` in `ReviewForm.vue`). |
| `status` | `VARCHAR(20)` | NO | `'published'` | `CHECK (status IN ('published', 'flagged', 'removed'))`, Indexed | Moderation lifecycle state controlling public visibility. |
| `moderated_by` | `INTEGER` | YES | `NULL` | `FK -> auth_user(id)` (`ON DELETE SET NULL`), Indexed | Optional FK to the administrator who flagged or removed the review. |
| `created_at` | `TIMESTAMPTZ` | NO | `CURRENT_TIMESTAMP` | `NOT NULL`, Indexed | Submission timestamp with timezone. |
| `updated_at` | `TIMESTAMPTZ` | NO | `CURRENT_TIMESTAMP` | `CHECK (updated_at >= created_at)` | Timestamp of the most recent review edit or moderation action. |

---

### 3.3 Normalization Analysis (UNF $\to$ 1NF $\to$ 2NF $\to$ 3NF $\to$ BCNF)

Diskover++ provides an unusually concrete real-world normalization case study because the repository's SQL snapshot (`backend/EndGame.sql`) preserves the project's **legacy unnormalized tables** (`location_before`, `image_before`, `inside_before`, `administrator_before`) alongside the refactored Django tables. Below we trace the formal normalization process from an unnormalized campus directory form through **1NF, 2NF, 3NF, and BCNF**.

#### Step 0: Unnormalized Form (UNF)
Representing a campus location listing together with its category styling, photos, tags, interior subareas, and visitor reviews in a single nested record yields:

> **LOCATION_UNF**(`location_id`, `location_name`, `description`, `more_info`, `lat`, `lng`, `location_url`, `category_name`, `category_image`, `category_url`, `marker`, `route_marker`, `route_color`, `{img_url}`, `{tag_name}`, `{subarea_id, subarea_name}`, `{review_id, author_name, rating, title, comment, status, created_at, mod_username, mod_email}`)

**Anomalies observed directly in Diskover++'s legacy `*_before` tables**:
- **Repeating groups & multi-valued attributes**: Locations such as *Area 2* and *CASAA Food Court* have 3 images, *Malcolm Hall Comfort Rooms* has 6 images, *EEEI* has 64 subareas, and buildings carry multiple tags and multiple reviews.
- **Update anomalies**: In `location_before`, the category name string was repeated across all 890 rows. When the team renamed `"College Buildings"` to `"Buildings"` and `"Food Service"` to `"Food Services"`, every row had to be updated or drifted into inconsistent labels.
- **Deletion & Insertion anomalies**: A new category like `"Entrances/Exits"` or an uploaded staged photo like `"math_parking_1.JPG"` could not be stored unless attached to a dummy location row; conversely, deleting the last location in a category erased the category's marker icon and route color metadata.
- **Natural-key fragility**: `image_before(location, img_url)` and `inside_before(room, building)` joined tables on mutable `VARCHAR(100)` location names rather than immutable surrogate IDs, so correcting a typo in a building name broke all child image and room references.

---

#### Step 1: First Normal Form (1NF)
**Rule**: Every attribute must hold atomic (indivisible) values, there must be no repeating groups, and each relation must have a primary key.

We flatten all repeating groups into separate atomic relations with explicit primary keys:
1. **LOCATION_1NF**(`location_id` [PK], `name`, `description`, `more_info`, `lat`, `lng`, `url`, `category_id`, `category_name`, `category_image`, `category_url`, `marker`, `route_marker`, `route_color`)
2. **LOCATION_IMAGE_1NF**(`location_id` [PK], `image_id` [PK], `location_name`, `img_url`)
3. **LOCATION_TAG_1NF**(`location_id` [PK], `tag_id` [PK], `location_name`, `tag_name`)
4. **SUBAREA_1NF**(`sub_id` [PK], `building_id`, `sub_name`, `building_name`)
5. **REVIEW_1NF**(`review_id` [PK], `location_id`, `author_name`, `rating`, `title`, `comment`, `status`, `created_at`, `updated_at`, `moderated_by`, `mod_username`, `mod_email`, `mod_is_staff`)

All attributes are now atomic and each table has a defined primary key. However, **partial dependencies** exist on composite keys (`LOCATION_IMAGE_1NF`, `LOCATION_TAG_1NF`), and **transitive dependencies** remain on non-key attributes.

---

#### Step 2: Second Normal Form (2NF)
**Rule**: Must be in 1NF and have **no partial dependencies** (no non-prime attribute may depend on only a proper subset of a candidate key).

Analyzing functional dependencies in the composite-key relations:
- In **LOCATION_IMAGE_1NF** with PK `(location_id, image_id)`:
  - `location_id` $\to$ `location_name` *(partial dependency!)*
  - `image_id` $\to$ `img_url` *(partial dependency!)*
- In **LOCATION_TAG_1NF** with PK `(location_id, tag_id)`:
  - `location_id` $\to$ `location_name` *(partial dependency!)*
  - `tag_id` $\to$ `tag_name` *(partial dependency!)*

We decompose these relations to eliminate all partial dependencies, extracting standalone `image` and `tag` entity tables and pure associative bridge tables (`image_location`, `tag_location`, with surrogate PK `id` plus `UNIQUE` on the natural FK pair to align cleanly with Django's ORM):
- **IMAGE**(`id` [PK], `img_url` [UK])
- **IMAGE_LOCATION**(`id` [PK], `image_id` [FK, UK], `location_id` [FK, UK])
- **TAG**(`id` [PK], `name` [UK])
- **TAG_LOCATION**(`id` [PK], `tag_id` [FK, UK], `location_id` [FK, UK])

All remaining tables (`LOCATION_1NF`, `SUBAREA_1NF`, `REVIEW_1NF`) have single-column primary keys and therefore trivially satisfy 2NF.

---

#### Step 3: Third Normal Form (3NF)
**Rule**: Must be in 2NF and have **no transitive dependencies** (no non-prime attribute may be transitively dependent on a candidate key via another non-prime attribute).

Analyzing transitive dependencies in the 2NF relations:
1. In **LOCATION_1NF**:
   - `location_id` $\to$ `category_id`
   - `category_id` $\to$ `{category_name, category_image, category_url, marker, route_marker, route_color}` *(transitive dependency!)*
   - **Decomposition**: Extract **CATEGORY**(`id` [PK], `name`, `image`, `url`, `marker`, `route_marker`, `route_color`) and retain only `category_id` (FK) in **LOCATION**.
2. In **SUBAREA_1NF**:
   - `sub_id` $\to$ `sub_name` (already stored in `location`) and `sub_id` $\to$ `building_id` $\to$ `building_name` *(transitive dependency!)*
   - **Decomposition**: Remove redundant name attributes, leaving pure key relation **SUBAREA**(`sub_id` [PK, FK], `building_id` [FK]).
3. In **REVIEW_1NF**:
   - `review_id` $\to$ `moderated_by` $\to$ `{mod_username, mod_email, mod_is_staff}` *(transitive dependency!)*
   - **Decomposition**: Extract **AUTH_USER**(`id` [PK], `username`, `password`, `first_name`, `last_name`, `email`, `is_superuser`, `is_staff`, `is_active`, `date_joined`, `last_login`) and retain only `moderated_by` (FK) in **REVIEW**.

**Important Design Verification — Coordinates on Subareas**:
One might ask whether storing `(lat, lng)` on subareas creates a transitive dependency `sub_id` $\to$ `building_id` $\to$ `(lat, lng)`. Inspecting UP Diliman's actual dataset proves this is **not** a functional dependency: interior subareas can carry distinct entrance or wing coordinates (for example, `CAL Library` is pinned at `(14.6527004, 121.0670010)` whereas `CAL` main building is at `(14.6526833, 121.0673830)`, and `Palma Hall Toilets (Males)` vs. `(Females)` have distinct left-wing and right-wing longitudes). Therefore, `(lat, lng)` depends strictly on `location.id`, preserving 3NF.

---

#### Step 4: Boyce-Codd Normal Form (BCNF) Verification
**Rule**: For every non-trivial functional dependency $X \to Y$, $X$ must be a **superkey** of the relation.

| Final Relation | Candidate Key(s) | Non-Trivial Functional Dependencies | BCNF Check |
| :--- | :--- | :--- | :---: |
| `category` | `{id}`, `{name}`, `{url}` (non-null) | `id` $\to$ all; `name` $\to$ all; `url` $\to$ all | **BCNF** |
| `location` | `{id}`, `{url}` (non-null) | `id` $\to$ all; `url` $\to$ all | **BCNF** |
| `subarea` | `{sub_id}` | `sub_id` $\to$ `building_id` | **BCNF** |
| `image` | `{id}`, `{img_url}` | `id` $\to$ `img_url`; `img_url` $\to$ `id` | **BCNF** |
| `image_location` | `{id}`, `{image_id, location_id}` | `id` $\to$ `(image_id, location_id)`; `(image_id, location_id)` $\to$ `id` | **BCNF** |
| `tag` | `{id}`, `{name}` | `id` $\to$ `name`; `name` $\to$ `id` | **BCNF** |
| `tag_location` | `{id}`, `{tag_id, location_id}` | `id` $\to$ `(tag_id, location_id)`; `(tag_id, location_id)` $\to$ `id` | **BCNF** |
| `auth_user` | `{id}`, `{username}` | `id` $\to$ all; `username` $\to$ all | **BCNF** |
| `review` | `{id}` | `id` $\to$ all | **BCNF** |

Every determinant across all 9 relations is a candidate key (superkey). Thus, the entire Diskover++ schema achieves **3NF and BCNF**, eliminating insertion, update, and deletion anomalies while preserving lossless joins and dependency preservation.

---

## 4. Implementation

### 4.1 Database Management System Overview
Diskover++ runs on **PostgreSQL 16** (official `postgres:16` Docker image provisioned via `docker-compose.yml` under container name `diskover-postgres` with persistent volume `diskover-pgdata` and `pg_isready` health checks). PostgreSQL was chosen because:
- **Strict ACID & MVCC Concurrency**: Concurrent campus visitors reading map searches and location details never block administrators executing multi-table CRUD updates (`AdminLocationViewSet`), and failed writes roll back cleanly without corrupting hierarchy or M:N bindings.
- **Rich Constraint & Indexing Engine**: Supports regex `CHECK` constraints (`~`), `GENERATED BY DEFAULT AS IDENTITY` primary keys, `varchar_pattern_ops` and expression (`LOWER(name)`) B-Tree indexes for fast search queries, partial/filtered aggregates (`FILTER (WHERE ...)`), CTEs, and window functions.
- **First-Class Django Integration**: Native support through `django.db.backends.postgresql` and `psycopg2-binary` (v2.9.10), with seamless future extensibility to **PostGIS** if polygon footprints or spatial R-Tree indexing are later required.

### 4.2 Software Architecture & Database Ecosystem Position

Diskover++ follows a decoupled **three-tier client-server architecture** where PostgreSQL 16 serves as the authoritative persistence layer behind the Django REST Framework API.

```mermaid
flowchart LR
    subgraph Client["Presentation Tier (Browser / Vite :5173)"]
        VUE["Vue 3 + Vuetify 4 SPA"]
        PINIA["Pinia Stores (auth, map, search, details)"]
        LEAFLET["Leaflet Map + Jeepney Overlays"]
        REVUI["ReviewList & ReviewForm"]
    end

    subgraph External["External Map & Routing Services"]
        OSM["OpenStreetMap Tile Server"]
        OSRM["OSRM Routing Engine (:5001)"]
    end

    subgraph App["Application Tier (Django 5.1.6 :8000)"]
        DRF["Django REST Framework ViewSets & Serializers"]
        JWT["SimpleJWT Auth & Token Blacklist"]
        DADMIN["Django Admin Console (/super/)"]
        ORM["Django ORM + psycopg2 Driver"]
        STATIC["Static Media Files (/static/images/)"]
    end

    subgraph Data["Data Tier (Docker: diskover-postgres :5432)"]
        PG[("PostgreSQL 16 Database (diskover)")]
        SEED["Seed & Migration CLI (seed-db.sh / manage.py)"]
    end

    VUE --> PINIA
    VUE --> LEAFLET
    VUE --> REVUI
    LEAFLET --> OSM
    LEAFLET --> OSRM
    PINIA -->|"Axios HTTP/JSON + Bearer JWT"| DRF
    PINIA -->|"POST /diskover_api/token/"| JWT
    REVUI -->|"Target REST API (migrating from localStorage)"| DRF
    DRF --> ORM
    DRF --> STATIC
    JWT --> ORM
    DADMIN --> ORM
    ORM -->|"SQL over TCP :5432"| PG
    SEED -->|"psql / DDL migrations"| PG
```

#### Components with Direct Integrations to PostgreSQL

| Component | Repository Path | Direct Integration Role |
| :--- | :--- | :--- |
| **Django ORM & `psycopg2`** | `backend/diskover_plus_3/settings.py`, `backend/diskover_api/models.py` | Primary database adapter translating ORM queries and raw sequence cursors (`Location.reset_id_sequence()`, `Image.reset_id_sequence()`) into parameterized PostgreSQL SQL over TCP port `5432`. |
| **DRF ViewSets & Serializers** | `backend/diskover_api/views.py`, `backend/diskover_api/serializers.py` | Executes filtered catalog reads (`LocationViewSet`, `PublicCategoryViewSet`, `PublicTagViewSet`), Haversine proximity retrieval (`LocationRetrieveSerializer`), and multi-table admin CRUD (`AdminLocationViewSet`, `AdminLocationImageViewSet`, `AdminImageViewSet`, `CategoryViewSet`, `TagViewSet`). |
| **Django Auth & SimpleJWT** | `backend/diskover_plus_3/urls.py`, `settings.py` | Authenticates admins against `auth_user` and persists refresh token rotation/blacklisting records (`rest_framework_simplejwt.token_blacklist`) in PostgreSQL. |
| **Django Admin (`/super/`)** | `backend/diskover_api/admin.py` | Direct server-rendered administrative console reading/writing `Category`, `Location`, `Subarea`, `Image`, and `django_admin_log`. |
| **Database Seed & Migration Tooling** | `scripts/seed-db.sh`, `backend/manage.py`, `backend/diskover_api/migrations/` | Provisions schemas, applies migrations (`migrate`), and loads/resets snapshots (`EndGame.sql` or `cs165/sql/*.sql`) directly via `psql`. |

*Indirect consumers*: The Vue 3 frontend (`frontend/src/`), Pinia stores, and Leaflet never connect directly to PostgreSQL; they communicate exclusively through Axios HTTP requests to `/diskover_api/*`, while OpenStreetMap and OSRM operate as external tile/routing services consuming coordinate pairs returned by the API.

### 4.3 Database Model Justification & Non-Relational Considerations
Diskover++ relies strictly on the **relational model (PostgreSQL 16)** as its system of record because campus data exhibits highly structured schemas, strict parent-child hierarchies (`subarea`), clean M:N cross-references (`image_location`, `tag_location`), and strong consistency requirements during admin edits.

Two architectural nuances in the repository warrant explicit mention:
1. **Browser `localStorage` Review Prototype (`frontend/src/services/reviews.ts`)**: During CS 191 sprint iteration, the Location Reviews UI (`ReviewForm.vue`, `ReviewList.vue`, `StarRating.vue`) was first built against a browser `localStorage` key-value stub (`diskover-reviews`). Because `localStorage` is isolated per browser, volatile, unqueryable across users, and lacks foreign-key validation against `location.id`, this CS 165 database design **migrates reviews into the relational `review` table** in PostgreSQL with full `FK`, `CHECK`, and moderation support.
2. **External Geospatial Services (OSM & OSRM) vs. PostGIS**: Map raster tiles (OpenStreetMap) and road-network shortest-path graphs (OSRM) are purpose-built external services optimized for tile rendering and graph contraction hierarchies. Storing campus point-of-interest coordinates (`lat`, `lng`) relationally in PostgreSQL provides clean interoperability with Leaflet/OSRM today while keeping a low-friction upgrade path to **PostGIS** (`GEOGRAPHY(Point, 4326)` + GiST spatial indexing) if campus-wide spatial polygons are added later.

### 4.4 Schema Hardening Summary & DDL Implementation

Auditing the repository's existing `backend/EndGame.sql` and `backend/diskover_api/models.py` revealed several constraint gaps that were tightened in our CS 165 DDL script (`cs165/sql/01_schema_ddl.sql`):

| Audit Finding in Legacy `EndGame.sql` / `models.py` | Risk | Hardened CS 165 DDL Fix |
| :--- | :--- | :--- |
| `location.category_id` FK omitted `ON DELETE SET NULL` in `EndGame.sql` (despite Django's `on_delete=SET_NULL`). | Direct SQL category deletion fails with FK error instead of nullifying safely. | Explicit `ON UPDATE CASCADE ON DELETE SET NULL`. |
| `image_location` allowed `NULL` FKs and lacked `UNIQUE(image_id, location_id)`. | Duplicate or orphaned image-location bindings. | `NOT NULL` on both FKs + `CONSTRAINT uq_image_location_pair UNIQUE (image_id, location_id)`. |
| `subarea` lacked a self-reference guard. | A building could accidentally be set as its own subarea. | `CONSTRAINT ck_subarea_not_self CHECK (building_id IS NULL OR sub_id <> building_id)`. |
| No `CHECK` constraints on `lat`, `lng`, `route_color`, or blank strings. | Invalid coordinates, malformed CSS colors, or empty names could enter via API/SQL. | Added WGS-84 range `CHECK`s, hex regex `CHECK`, and `BTRIM(col) <> ''` checks. |
| `category.name`, `tag.name`, and `image.img_url` lacked `UNIQUE` constraints. | Duplicate categories, tags, or image entries. | Added `uq_category_name`, `uq_tag_name`, `uq_image_img_url`. |
| Reviews stored only in browser `localStorage` (`reviews.ts`). | Data siloed per device, no moderation, no cross-campus rating analytics. | Added normalized `review` table with `rating BETWEEN 1 AND 5`, `status` workflow, and `moderated_by` FK. |

#### Complete DDL Script (`cs165/sql/01_schema_ddl.sql`)

```sql
CREATE SCHEMA IF NOT EXISTS diskover_cs165;
SET search_path TO diskover_cs165, public;

CREATE TABLE category (
    id           INTEGER GENERATED BY DEFAULT AS IDENTITY,
    name         VARCHAR(50)  NOT NULL,
    image        VARCHAR(260),
    url          VARCHAR(50),
    marker       VARCHAR(260),
    route_marker VARCHAR(260),
    route_color  VARCHAR(7),
    CONSTRAINT pk_category PRIMARY KEY (id),
    CONSTRAINT uq_category_name UNIQUE (name),
    CONSTRAINT uq_category_url UNIQUE (url),
    CONSTRAINT ck_category_name_not_blank CHECK (BTRIM(name) <> ''),
    CONSTRAINT ck_category_route_color_hex CHECK (
        route_color IS NULL OR route_color ~ '^#[0-9A-Fa-f]{6}$'
    )
);

CREATE TABLE location (
    id          INTEGER GENERATED BY DEFAULT AS IDENTITY,
    name        VARCHAR(100)     NOT NULL,
    description TEXT,
    more_info   TEXT,
    lat         DOUBLE PRECISION NOT NULL,
    lng         DOUBLE PRECISION NOT NULL,
    url         VARCHAR(100),
    category_id INTEGER,
    CONSTRAINT pk_location PRIMARY KEY (id),
    CONSTRAINT fk_location_category
        FOREIGN KEY (category_id) REFERENCES category (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT uq_location_url UNIQUE (url),
    CONSTRAINT ck_location_name_not_blank CHECK (BTRIM(name) <> ''),
    CONSTRAINT ck_location_lat_range CHECK (lat BETWEEN -90.0 AND 90.0),
    CONSTRAINT ck_location_lng_range CHECK (lng BETWEEN -180.0 AND 180.0)
);

CREATE TABLE subarea (
    sub_id      INTEGER NOT NULL,
    building_id INTEGER,
    CONSTRAINT pk_subarea PRIMARY KEY (sub_id),
    CONSTRAINT fk_subarea_sub
        FOREIGN KEY (sub_id) REFERENCES location (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_subarea_building
        FOREIGN KEY (building_id) REFERENCES location (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_subarea_not_self CHECK (
        building_id IS NULL OR sub_id <> building_id
    )
);

CREATE TABLE image (
    id      INTEGER GENERATED BY DEFAULT AS IDENTITY,
    img_url VARCHAR(260) NOT NULL,
    CONSTRAINT pk_image PRIMARY KEY (id),
    CONSTRAINT uq_image_img_url UNIQUE (img_url),
    CONSTRAINT ck_image_url_not_blank CHECK (BTRIM(img_url) <> '')
);

CREATE TABLE image_location (
    id          INTEGER GENERATED BY DEFAULT AS IDENTITY,
    image_id    INTEGER NOT NULL,
    location_id INTEGER NOT NULL,
    CONSTRAINT pk_image_location PRIMARY KEY (id),
    CONSTRAINT fk_image_location_image
        FOREIGN KEY (image_id) REFERENCES image (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_image_location_location
        FOREIGN KEY (location_id) REFERENCES location (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT uq_image_location_pair UNIQUE (image_id, location_id)
);

CREATE TABLE tag (
    id   INTEGER GENERATED BY DEFAULT AS IDENTITY,
    name VARCHAR(30) NOT NULL,
    CONSTRAINT pk_tag PRIMARY KEY (id),
    CONSTRAINT uq_tag_name UNIQUE (name),
    CONSTRAINT ck_tag_name_not_blank CHECK (BTRIM(name) <> '')
);

CREATE TABLE tag_location (
    id          INTEGER GENERATED BY DEFAULT AS IDENTITY,
    tag_id      INTEGER NOT NULL,
    location_id INTEGER NOT NULL,
    CONSTRAINT pk_tag_location PRIMARY KEY (id),
    CONSTRAINT fk_tag_location_tag
        FOREIGN KEY (tag_id) REFERENCES tag (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_tag_location_location
        FOREIGN KEY (location_id) REFERENCES location (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT uq_tag_location_pair UNIQUE (tag_id, location_id)
);

CREATE TABLE auth_user (
    id           INTEGER GENERATED BY DEFAULT AS IDENTITY,
    username     VARCHAR(150) NOT NULL,
    password     VARCHAR(128) NOT NULL,
    first_name   VARCHAR(150) NOT NULL DEFAULT '',
    last_name    VARCHAR(150) NOT NULL DEFAULT '',
    email        VARCHAR(254) NOT NULL DEFAULT '',
    is_superuser BOOLEAN      NOT NULL DEFAULT FALSE,
    is_staff     BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active    BOOLEAN      NOT NULL DEFAULT TRUE,
    date_joined  TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_login   TIMESTAMPTZ,
    CONSTRAINT pk_auth_user PRIMARY KEY (id),
    CONSTRAINT uq_auth_user_username UNIQUE (username),
    CONSTRAINT ck_auth_user_username_not_blank CHECK (BTRIM(username) <> ''),
    CONSTRAINT ck_auth_user_email_format CHECK (
        email = '' OR POSITION('@' IN email) > 1
    )
);

CREATE TABLE review (
    id           INTEGER GENERATED BY DEFAULT AS IDENTITY,
    location_id  INTEGER      NOT NULL,
    author_name  VARCHAR(80)  NOT NULL,
    rating       SMALLINT     NOT NULL,
    title        VARCHAR(100),
    comment      VARCHAR(500) NOT NULL,
    status       VARCHAR(20)  NOT NULL DEFAULT 'published',
    moderated_by INTEGER,
    created_at   TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_review PRIMARY KEY (id),
    CONSTRAINT fk_review_location
        FOREIGN KEY (location_id) REFERENCES location (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_review_moderator
        FOREIGN KEY (moderated_by) REFERENCES auth_user (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_review_author_not_blank CHECK (BTRIM(author_name) <> ''),
    CONSTRAINT ck_review_comment_not_blank CHECK (BTRIM(comment) <> ''),
    CONSTRAINT ck_review_rating_range CHECK (rating BETWEEN 1 AND 5),
    CONSTRAINT ck_review_status_valid CHECK (
        status IN ('published', 'flagged', 'removed')
    ),
    CONSTRAINT ck_review_timestamps CHECK (updated_at >= created_at)
);

-- Strategic Indexes (full index block included in cs165/sql/01_schema_ddl.sql)
CREATE INDEX idx_location_name_pattern  ON location (name varchar_pattern_ops);
CREATE INDEX idx_location_name_lower    ON location (LOWER(name));
CREATE INDEX idx_location_category_id   ON location (category_id);
CREATE INDEX idx_location_lat_lng       ON location (lat, lng);
CREATE INDEX idx_subarea_building_id    ON subarea (building_id);
CREATE INDEX idx_image_location_loc_id  ON image_location (location_id);
CREATE INDEX idx_image_location_img_id  ON image_location (image_id);
CREATE INDEX idx_tag_location_loc_id    ON tag_location (location_id);
CREATE INDEX idx_tag_location_tag_id    ON tag_location (tag_id);
CREATE INDEX idx_review_loc_status_date ON review (location_id, status, created_at DESC);
CREATE INDEX idx_review_moderated_by    ON review (moderated_by);
```

---

## 5. Use Cases & SQL Queries

### 5.1 ACID Transactions (`cs165/sql/03_transactions.sql`)

All operational writes are encapsulated in explicit `BEGIN; ... COMMIT;` / `ROLLBACK;` transactions corresponding directly to Diskover++'s functional workflows.

#### TX1 (`INSERT`): Atomic Multi-Table Provisioning of a Building, Subarea, Tags, and Images
*Functional Specification*: Admin Location Creation (`POST /diskover_api/admin/locations/` + image binding). Adds the UP Diliman Department of Computer Science building (*AECH*) and its interior lecture room (*DCS Lecture Room 304*) atomically across `location`, `subarea`, `tag_location`, `image`, and `image_location`.

```sql
BEGIN;
INSERT INTO location (id, name, description, more_info, lat, lng, url, category_id) VALUES
    (900, 'Alumni Engineers Centennial Hall (AECH / DCS)',
     'Houses the Department of Computer Science (DCS) and engineering research laboratories in UP Diliman.',
     'Located along Velasquez Street in the Engineering Complex, beside EEEI. Accessible via Ikot and Toki jeepney routes.',
     14.6489100, 121.0685600, 'alumni-engineers-centennial-hall-aech', 1),
    (901, 'DCS Lecture Room 304',
     'Air-conditioned computer science lecture room equipped with dual projectors and whiteboard.',
     'Located on the 3rd floor of the Alumni Engineers Centennial Hall (AECH).',
     14.6489100, 121.0685600, 'dcs-lecture-room-304', 2);

INSERT INTO subarea (sub_id, building_id) VALUES (901, 900);
INSERT INTO tag_location (tag_id, location_id) VALUES (1, 900), (5, 901), (6, 901);
INSERT INTO image (id, img_url) VALUES (900, 'aech-dcs-facade.jpg'), (901, 'dcs-room-304.jpg');
INSERT INTO image_location (image_id, location_id) VALUES (900, 900), (901, 901);
COMMIT;
```

*Verified Post-Transaction State*:

| id | location_name | category | parent_building | tag_count | image_count |
| :---: | :--- | :--- | :--- | :---: | :---: |
| 900 | Alumni Engineers Centennial Hall (AECH / DCS) | Buildings | `NULL` | 1 | 1 |
| 901 | DCS Lecture Room 304 | Rooms | Alumni Engineers Centennial Hall (AECH / DCS) | 2 | 1 |

---

#### TX2 (`INSERT`): Visitor Review Submission
*Functional Specification*: Visitor submits a 5-star review via `ReviewForm.vue` for *AECH / DCS* (`location_id = 900`).

```sql
BEGIN;
INSERT INTO review (location_id, author_name, rating, title, comment, status, created_at, updated_at)
VALUES (900, 'Elena', 5, 'Modern CS labs and clear signage',
        'Easy to locate from Velasquez St. and the subarea room directory helped me find Room 304 quickly.',
        'published', '2026-03-29 10:15:00+08', '2026-03-29 10:15:00+08');
COMMIT;
```

*Verified Result*: `Alumni Engineers Centennial Hall (AECH / DCS)` $\to$ `published_reviews = 1`, `avg_rating = 5.00`.

---

#### TX3 (`UPDATE`): Repair Orphaned Subarea & Atomically Replace Location Tags
*Functional Specification*: Admin Location Update (`PATCH /diskover_api/admin/locations/<id>/`). Repairs the real unassigned subarea found in `EndGame.sql` (`sub_id = 48`, *CHE Room E*, where `building_id IS NULL`) by linking it to *CHE Gusali 2* (`id = 2`), and updates *Palma Hall* (`id = 15`) metadata plus its full tag set.

```sql
BEGIN;
UPDATE subarea SET building_id = 2 WHERE sub_id = 48 AND building_id IS NULL;

UPDATE location
SET more_info = 'Palma Hall is located along the Roxas Ave. segment of the Academic Oval. All campus jeepney routes (Ikot, Toki, Katipunan, PHILCOA, SM North) stop nearby.'
WHERE id = 15;

DELETE FROM tag_location WHERE location_id = 15;
INSERT INTO tag_location (tag_id, location_id) VALUES (1, 15), (3, 15), (6, 15);
COMMIT;
```

*Verified Results*:
- `sub_id = 48` (`CHE Room E`) $\to$ `assigned_building = College of Home Economics Gusali 2 (CHE)`
- `Palma Hall (PH)` $\to$ `updated_tags = Academic Oval, College Buildings, Study Space`

---

#### TX4 (`UPDATE`): Image Rebinding & Review Moderation Audit Trail
*Functional Specification*: Admin binds a new photo to photo-less room *LAW 203* (`id = 83`), reclaims unbound staged image `math_parking_1.JPG` (`image_id = 45`) for *MBAn* (`id = 4`), and moderator `review_mod` (`auth_user.id = 3`) removes flagged spam review `id = 18`.

```sql
BEGIN;
INSERT INTO image (id, img_url) VALUES (902, 'law-203-classroom.jpg');
INSERT INTO image_location (image_id, location_id) VALUES (902, 83), (45, 4);

UPDATE review
SET status = 'removed', moderated_by = 3, updated_at = '2026-03-29 11:00:00+08'
WHERE id = 18 AND status = 'flagged';
COMMIT;
```

*Verified Result*: Review `18` (`Area 2`, author `SpamBot`) transitions to `status = 'removed'`, `moderated_by_user = 'review_mod'`, `updated_at = '2026-03-29 11:00:00+08'`.

---

#### TX5 (`DELETE`): Referential Integrity Verification (`ON DELETE SET NULL` vs. `ON DELETE CASCADE`)
*Functional Specification*: Validates all three deletion endpoints (`DELETE /admin/categories/<id>/`, `DELETE /admin/images/<id>/`, `DELETE /admin/locations/<id>/`) using temporary event records (`category.id = 99`, `location.id IN (990, 991)`):
1. `DELETE FROM category WHERE id = 99;` $\to$ **`ON DELETE SET NULL`** preserves both `location` rows (`990`, `991`) with `category_id = NULL`.
2. `DELETE FROM image WHERE id = 991;` $\to$ **`ON DELETE CASCADE`** removes the `image_location` link while keeping `location 990` and its other photo (`image_id = 990`) intact.
3. `DELETE FROM location WHERE id = 990;` $\to$ **`ON DELETE CASCADE`** removes the child `subarea`, `image_location`, `tag_location`, and `review` rows automatically, leaving **0 orphaned records** across all four dependent tables.

---

#### TX6 (`ROLLBACK`): DBMS Constraint Enforcement Verification
Automated negative test cases wrapped in exception-handling subtransactions (`DO $$ ... EXCEPTION ... END $$` inside `BEGIN; ... ROLLBACK;`) confirmed that all five constraint classes actively block invalid mutations at the database layer:
- `rating = 6` $\to$ rejected by `ck_review_rating_range` (`CHECK` violation)
- `lat = 95.5` $\to$ rejected by `ck_location_lat_range` (`CHECK` violation)
- `subarea(1, 1)` $\to$ rejected by `ck_subarea_not_self` (`CHECK` violation)
- `route_color = 'maroon'` $\to$ rejected by `ck_category_route_color_hex` (`CHECK` violation)
- Duplicate `tag_location(1, 1)` $\to$ rejected by `uq_tag_location_pair` (`UNIQUE` violation)

---

### 5.2 Analytical Queries (`cs165/sql/04_analytical_queries.sql`)

All 8 analytical queries below were executed and verified against the baseline seeded sample dataset (37 UP Diliman locations, 9 categories, 12 subareas, 46 images, 6 tags, 19 reviews).

#### AQ1: Campus Category Distribution & Coverage Gap Analysis
Identifies how campus locations are distributed and flags provisioned but unpopulated categories.

```sql
SELECT
    c.id AS category_id,
    c.name AS category_name,
    COUNT(l.id) AS location_count,
    ROUND(100.0 * COUNT(l.id) / NULLIF(SUM(COUNT(l.id)) OVER (), 0), 2) AS pct_of_campus,
    CASE
        WHEN COUNT(l.id) = 0 THEN 'Unpopulated Gap'
        WHEN COUNT(l.id) < 3 THEN 'Low Coverage'
        ELSE 'Active'
    END AS coverage_status
FROM category c
LEFT JOIN location l ON l.category_id = c.id
GROUP BY c.id, c.name
ORDER BY location_count DESC, c.id ASC;
```

*Verified Output*:

| category_id | category_name | location_count | pct_of_campus | coverage_status |
| :---: | :--- | :---: | :---: | :--- |
| 1 | Buildings | 11 | 29.73% | Active |
| 2 | Rooms | 11 | 29.73% | Active |
| 3 | Food Services | 4 | 10.81% | Active |
| 5 | Comfort Rooms | 4 | 10.81% | Active |
| 4 | Parking Areas | 3 | 8.11% | Active |
| 6 | Jeepney Stops | 3 | 8.11% | Active |
| 8 | Landmarks | 1 | 2.70% | Low Coverage |
| 7 | Entrances/Exits | 0 | 0.00% | Unpopulated Gap |
| 9 | Offices/Facilities | 0 | 0.00% | Unpopulated Gap |

*Insight*: Mirrors the exact gap present in the full 890-location `EndGame.sql` snapshot, where `Entrances/Exits`, `Landmarks`, and `Offices/Facilities` were defined in `category` but left empty—guiding CS 191 curators on where campus mapping effort is needed next.

---

#### AQ2: Top Buildings Ranked by Subarea Density & Interior Breakdown
Uses `DENSE_RANK()` and PostgreSQL `FILTER (WHERE ...)` conditional aggregation to profile interior room and comfort room coverage per building.

```sql
SELECT
    DENSE_RANK() OVER (ORDER BY COUNT(s.sub_id) DESC) AS density_rank,
    b.id AS building_id,
    b.name AS building_name,
    COUNT(s.sub_id) AS total_subareas,
    COUNT(s.sub_id) FILTER (WHERE sc.name = 'Rooms')         AS mapped_rooms,
    COUNT(s.sub_id) FILTER (WHERE sc.name = 'Comfort Rooms') AS mapped_comfort_rooms
FROM location b
JOIN category bc ON bc.id = b.category_id AND bc.name = 'Buildings'
LEFT JOIN subarea s   ON s.building_id = b.id
LEFT JOIN location sl ON sl.id = s.sub_id
LEFT JOIN category sc ON sc.id = sl.category_id
GROUP BY b.id, b.name
HAVING COUNT(s.sub_id) > 0
ORDER BY total_subareas DESC, b.name ASC;
```

*Verified Output*:

| density_rank | building_id | building_name | total_subareas | mapped_rooms | mapped_comfort_rooms |
| :---: | :---: | :--- | :---: | :---: | :---: |
| 1 | 1 | College of Arts and Letters (CAL) | 3 | 3 | 0 |
| 2 | 438 | Electrical and Electronics Engineering Institute (EEEI) | 2 | 2 | 0 |
| 2 | 310 | Institute of Mathematics Main Building (MB) | 2 | 2 | 0 |
| 2 | 3 | UP School of Economics (SE) | 2 | 2 | 0 |
| 3 | 6 | Bocobo Hall (Law Center) (BOC) | 1 | 0 | 1 |
| 3 | 11 | Malcolm Hall (LAW) (College of Law) | 1 | 1 | 0 |

---

#### AQ3: Location Rating Leaderboard & Satisfaction Summary
Combines a CTE, `HAVING COUNT(r.id) >= 2`, and `RANK() OVER (PARTITION BY category_name ...)` to surface top-rated destinations while filtering out flagged/removed reviews.

```sql
WITH location_ratings AS (
    SELECT
        l.id AS location_id, l.name AS location_name, c.name AS category_name,
        COUNT(r.id) AS published_reviews,
        ROUND(AVG(r.rating)::NUMERIC, 2) AS avg_rating,
        COUNT(r.id) FILTER (WHERE r.rating = 5) AS five_star_count,
        COUNT(r.id) FILTER (WHERE r.rating <= 3) AS low_rating_count
    FROM location l
    JOIN category c ON c.id = l.category_id
    JOIN review r   ON r.location_id = l.id AND r.status = 'published'
    GROUP BY l.id, l.name, c.name
    HAVING COUNT(r.id) >= 2
)
SELECT
    category_name,
    RANK() OVER (PARTITION BY category_name ORDER BY avg_rating DESC, published_reviews DESC) AS category_rank,
    location_name, published_reviews, avg_rating, five_star_count, low_rating_count
FROM location_ratings
ORDER BY avg_rating DESC, published_reviews DESC, location_name ASC;
```

*Verified Output*:

| category_name | category_rank | location_name | published_reviews | avg_rating | five_star_count | low_rating_count |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: |
| Food Services | 1 | Area 2 | 3 | 4.67 | 2 | 0 |
| Buildings | 1 | College of Arts and Letters (CAL) | 3 | 4.67 | 2 | 0 |
| Buildings | 2 | Electrical and Electronics Engineering Institute (EEEI) | 2 | 4.50 | 1 | 0 |
| Buildings | 2 | UP School of Economics (SE) | 2 | 4.50 | 1 | 0 |
| Food Services | 2 | CASAA Food Court | 2 | 3.50 | 0 | 1 |
| Buildings | 4 | Palma Hall (PH) | 2 | 3.50 | 0 | 1 |

---

#### AQ4: Geospatial Proximity Analysis — Nearby Locations Within 150 Meters
Translates the Python loop inside `LocationRetrieveSerializer.get_nearby_locations()` (`backend/diskover_api/serializers.py`, `DISTANCE_THRESHOLD = 150` m) directly into set-based SQL using the Haversine formula around *College of Arts and Letters (CAL)* (`id = 1`), excluding `Rooms`.

```sql
WITH origin AS (
    SELECT id, name, lat, lng FROM location WHERE id = 1
),
distances AS (
    SELECT
        l.id AS nearby_id, l.name AS nearby_name, c.name AS category_name,
        ROUND((
            6371000.0 * 2.0 * ASIN(SQRT(
                POWER(SIN(RADIANS(l.lat - o.lat) / 2.0), 2)
                + COS(RADIANS(o.lat)) * COS(RADIANS(l.lat))
                * POWER(SIN(RADIANS(l.lng - o.lng) / 2.0), 2)
            ))
        )::NUMERIC, 1) AS distance_meters
    FROM origin o
    JOIN location l ON l.id <> o.id
    JOIN category c ON c.id = l.category_id
    WHERE c.name <> 'Rooms'
)
SELECT nearby_id, nearby_name, category_name, distance_meters
FROM distances
WHERE distance_meters <= 150.0
ORDER BY distance_meters ASC;
```

*Verified Output*:

| nearby_id | nearby_name | category_name | distance_meters |
| :---: | :--- | :--- | :---: |
| 257 | CAL Jeepney Stop | Jeepney Stops | 68.3 |
| 203 | CAL Parking Lot 1 | Parking Areas | 78.8 |
| 189 | ASCAL Food Kiosks | Food Services | 130.6 |

*Insight*: Offloading Haversine filtering from Python object iteration (`Location.objects.filter(~Q(category__name="Rooms"))` over all 890 rows per request) into SQL enables index-assisted bounding-box pruning and eliminates redundant object serialization overhead.

---

#### AQ5: Media Completeness & Orphaned Asset Audit
Three-part audit measuring photo coverage percentage per category (`AQ5A`), listing locations without any images (`AQ5B`), and identifying staged/unbound images (`AQ5C`) via anti-joins (`LEFT JOIN ... WHERE il.id IS NULL`).

*Verified Outputs*:
- **AQ5A (Coverage Summary)**: `Buildings`, `Comfort Rooms`, `Food Services`, `Jeepney Stops`, and `Parking Areas` achieve **100.0%** photo coverage; `Rooms` is at **90.9%** (10/11); `Landmarks` is at **0.0%** (0/1).
- **AQ5B (Locations Missing Photos)**: `83 — LAW 203 (Rooms)` and `891 — Oblation Statue (Landmarks)`.
- **AQ5C (Unbound Staged Images)**: `45 — math_parking_1.JPG` and `256 — nismed_cafeteria.JPG` (real unbound files present in `EndGame.sql`).

---

#### AQ6: Tag Adoption & Multi-Tag Location Summary
Measures tag penetration across the campus catalog (`AQ6A`) and uses `STRING_AGG(t.name, ', ' ORDER BY t.name)` (`AQ6B`) to list multi-tagged locations (`HAVING COUNT(tl.tag_id) >= 2`).

*Verified Output (AQ6A — Tag Utilization)*:

| tag_id | tag_name | tagged_locations | pct_of_all_locations |
| :---: | :--- | :---: | :---: |
| 1 | College Buildings | 9 | 24.32% |
| 3 | Academic Oval | 5 | 13.51% |
| 5 | Air-Conditioned | 3 | 8.11% |
| 2 | Businesses | 3 | 8.11% |
| 4 | National Science Complex | 2 | 5.41% |
| 6 | Study Space | 1 | 2.70% |

*Verified Output (AQ6B — Multi-Tag Locations)*: 8 locations carry 2 tags—including `CAL Library` (`Air-Conditioned, Study Space`), 5 Academic Oval buildings (`Academic Oval, College Buildings`), and 2 National Science Complex math buildings (`College Buildings, National Science Complex`).

---

#### AQ7: Academic Building Amenity Accessibility Score (Within 300 Meters)
Joins academic `Buildings` against nearby `Food Services`, `Comfort Rooms`, `Parking Areas`, and `Jeepney Stops` within a 300-meter walking radius (~4-minute walk) to evaluate student convenience around campus buildings.

*Verified Output (Top 6 Buildings)*:

| building_name | food_within_300m | cr_within_300m | parking_within_300m | jeep_within_300m | total_nearby_amenities |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Palma Hall (PH) | 2 | 1 | 2 | 1 | **6** |
| College of Arts and Letters (CAL) | 1 | 1 | 2 | 1 | **5** |
| Melchor Hall (MH) (College of Engineering) | 1 | 2 | 0 | 0 | **3** |
| Bocobo Hall (Law Center) (BOC) | 0 | 2 | 0 | 0 | **2** |
| College of Home Economics Gusali 2 (CHE) | 1 | 0 | 1 | 0 | **2** |
| Malcolm Hall (LAW) (College of Law) | 0 | 2 | 0 | 0 | **2** |

*Insight*: Central Academic Oval buildings (*Palma Hall* and *CAL*) score highest in immediate multi-modal amenity access, whereas outer buildings (*EEEI*, *MB*, *MBAn*, *Quezon Hall*) have sparser mapped nearby amenities in the subset—highlighting priority zones for additional amenity mapping.

---

#### AQ8: Monthly Review Activity, Moderation Health & Cumulative Published Reviews
Aggregates review volume and moderation status by calendar month (`Asia/Manila` timezone) and computes cumulative published review growth via a running-sum window function.

*Verified Output*:

| review_month | total_submitted | published_count | flagged_count | removed_count | monthly_avg_published_rating | cumulative_published_reviews |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 2026-02 | 6 | 6 | 0 | 0 | 4.33 | 6 |
| 2026-03 | 13 | 12 | 1 | 0 | 4.08 | 18 |

---

## 6. Sample Data

### 6.1 Full Repository Snapshot vs. Curated CS 165 Seed
Diskover++ ships with a real UP Diliman PostgreSQL snapshot (`backend/EndGame.sql`) containing **890 locations**, **995 images**, **990 image-location links**, **597 subarea records**, **9 categories**, **2 tags**, and **2 admin accounts**. For clean, reproducible grading and live SQL demonstration, `cs165/sql/02_sample_data.sql` extracts a **self-contained, anonymized representative subset** directly from `EndGame.sql` enriched with tags and realistic reviews aligned with `frontend/src/services/reviews.ts`:

| Table | Full `EndGame.sql` Snapshot | Curated `02_sample_data.sql` | Anonymization & Curation Notes |
| :--- | :---: | :---: | :--- |
| `category` | 9 | **9** | All 9 authentic categories preserved verbatim (including empty gaps `7`, `9`). |
| `auth_user` | 2 | **3** | Real emails & PBKDF2 hashes replaced with synthetic demo placeholders (`admin_lead`, `map_curator`, `review_mod`). |
| `location` | 890 | **37** | 36 verbatim UP Diliman rows from `EndGame.sql` across all 6 active categories + 1 Landmark (*Oblation Statue*, exact coordinates from `vuePrototypes.ts`). |
| `subarea` | 597 | **12** | 11 interior room/CR-to-building links + 1 real unassigned row (`sub_id = 48`, *CHE Room E*, `building_id = NULL`) repaired in TX3. |
| `image` | 995 | **46** | 44 real bound location images + 2 real unbound images (`math_parking_1.JPG`, `nismed_cafeteria.JPG`) for audit queries. |
| `image_location` | 990 | **44** | Verbatim M:N links (including 3-photo galleries for *Area 2* and *CASAA* and 0-photo locations *LAW 203* and *Oblation Statue*). |
| `tag` | 2 | **6** | Original 2 tags (`College Buildings`, `Businesses`) + 4 UP Diliman domain tags (`Academic Oval`, `National Science Complex`, `Air-Conditioned`, `Study Space`). |
| `tag_location` | 1 | **23** | Original row `(1, 1, 2)` preserved + multi-tag assignments across buildings, food hubs, and air-conditioned rooms. |
| `review` | 0 *(in `localStorage`)* | **19** | Incorporates the 3 seeded reviews from `frontend/src/services/reviews.ts` (for *CAL* & *CHE*) + 16 anonymized alias reviews across Feb–Mar 2026 (including 1 flagged spam entry). |

### 6.2 Representative Sample Records

**Sample `category` Rows**:
| id | name | url | marker | route_color |
| :---: | :--- | :--- | :--- | :---: |
| 1 | Buildings | `college-buildings` | `schoolIcon.png` | `#1E90FF` |
| 2 | Rooms | `rooms` | `schoolIcon.png` | `#1E90FF` |
| 3 | Food Services | `food-service` | `foodIcon.png` | `#B22222` |
| 5 | Comfort Rooms | `comfort-rooms` | `toiletIcon.png` | `#FF7F50` |
| 6 | Jeepney Stops | `jeepney-stops` | `jeepstopIcon.png` | `#B22222` |

**Sample `location` Rows**:
| id | name | lat | lng | category_id |
| :---: | :--- | :---: | :---: | :---: |
| 1 | College of Arts and Letters (CAL) | 14.6526833 | 121.0673830 | 1 |
| 3 | UP School of Economics (SE) | 14.6558695 | 121.0736390 | 1 |
| 5 | CAL 309 | 14.6526833 | 121.0673830 | 2 |
| 193 | Area 2 | 14.6596479 | 121.0677640 | 3 |
| 257 | CAL Jeepney Stop | 14.6524334 | 121.0679630 | 6 |
| 438 | Electrical and Electronics Engineering Institute (EEEI) | 14.6496258 | 121.0686420 | 1 |

**Sample `review` Rows**:
| id | location_id | author_name | rating | title | status | created_at |
| :---: | :---: | :--- | :---: | :--- | :--- | :--- |
| 1 | 1 | Mika | 5 | Easy to find | `published` | `2026-02-14 09:30:00+08` |
| 2 | 1 | Paolo | 4 | Helpful location details | `published` | `2026-02-18 14:15:00+08` |
| 9 | 193 | Gab | 5 | Best budget meals | `published` | `2026-02-28 12:30:00+08` |
| 17 | 238 | Anon1 | 2 | Needs maintenance | `published` | `2026-03-22 15:00:00+08` |
| 18 | 193 | SpamBot | 1 | Promo link | `flagged` | `2026-03-24 22:05:00+08` |

---

## Appendix: Reproducing the Implementation on PostgreSQL 16

With Docker Desktop running, execute all four scripts cleanly against the repository's `diskover-postgres` container in one command:

```bash
# 1. Start PostgreSQL 16 container
pnpm db:up

# 2. Execute DDL, sample data, analytical queries, and ACID transactions
bash cs165/sql/run_postgres.sh
```

All tables are created inside the isolated `diskover_cs165` schema so the demo can be run repeatedly without affecting the CS 191 application's `public` schema loaded from `backend/EndGame.sql`.
