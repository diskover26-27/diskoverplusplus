-- =============================================================================
-- Diskover++ (UP Diliman Campus Map) — CS 165 Mini Project
-- File: 04_analytical_queries.sql
-- Target DBMS: PostgreSQL 16+
-- Description:
--   Eight analytical SQL queries supporting campus administration, wayfinding
--   coverage audits, geospatial proximity analysis, and visitor review analytics.
-- =============================================================================

SET search_path TO diskover_cs165, public;

-- =============================================================================
-- AQ1: Campus Category Distribution & Coverage Gap Analysis
-- Purpose: Measure how mapped UP Diliman locations are distributed across
--          categories and identify provisioned but empty categories.
-- =============================================================================
SELECT
    c.id AS category_id,
    c.name AS category_name,
    COUNT(l.id) AS location_count,
    ROUND(
        100.0 * COUNT(l.id) / NULLIF(SUM(COUNT(l.id)) OVER (), 0),
        2
    ) AS pct_of_campus,
    CASE
        WHEN COUNT(l.id) = 0 THEN 'Unpopulated Gap'
        WHEN COUNT(l.id) < 3 THEN 'Low Coverage'
        ELSE 'Active'
    END AS coverage_status
FROM category c
LEFT JOIN location l ON l.category_id = c.id
GROUP BY c.id, c.name
ORDER BY location_count DESC, c.id ASC;

-- =============================================================================
-- AQ2: Top Buildings Ranked by Subarea Density & Interior Breakdown
-- Purpose: Rank campus buildings by number of mapped interior subareas and
--          break down subareas into Rooms vs. Comfort Rooms.
-- =============================================================================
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

-- =============================================================================
-- AQ3: Location Rating Leaderboard & Satisfaction Summary (Published Reviews)
-- Purpose: Rank campus locations with >= 2 published reviews by average rating
--          and review volume, partitioned by category.
-- =============================================================================
WITH location_ratings AS (
    SELECT
        l.id AS location_id,
        l.name AS location_name,
        c.name AS category_name,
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
    RANK() OVER (
        PARTITION BY category_name
        ORDER BY avg_rating DESC, published_reviews DESC
    ) AS category_rank,
    location_name,
    published_reviews,
    avg_rating,
    five_star_count,
    low_rating_count
FROM location_ratings
ORDER BY avg_rating DESC, published_reviews DESC, location_name ASC;

-- =============================================================================
-- AQ4: Geospatial Proximity Analysis — Nearby Non-Room Locations Within 150 m
-- Purpose: SQL equivalent of LocationRetrieveSerializer.get_nearby_locations()
--          (backend/diskover_api/serializers.py, DISTANCE_THRESHOLD = 150 m)
--          using the Haversine formula around College of Arts and Letters (id=1).
-- =============================================================================
WITH origin AS (
    SELECT id, name, lat, lng
    FROM location
    WHERE id = 1  -- College of Arts and Letters (CAL)
),
distances AS (
    SELECT
        l.id AS nearby_id,
        l.name AS nearby_name,
        c.name AS category_name,
        ROUND(
            (
                6371000.0 * 2.0 * ASIN(
                    SQRT(
                        POWER(SIN(RADIANS(l.lat - o.lat) / 2.0), 2)
                        + COS(RADIANS(o.lat)) * COS(RADIANS(l.lat))
                        * POWER(SIN(RADIANS(l.lng - o.lng) / 2.0), 2)
                    )
                )
            )::NUMERIC,
            1
        ) AS distance_meters
    FROM origin o
    JOIN location l ON l.id <> o.id
    JOIN category c ON c.id = l.category_id
    WHERE c.name <> 'Rooms'
)
SELECT
    nearby_id,
    nearby_name,
    category_name,
    distance_meters
FROM distances
WHERE distance_meters <= 150.0
ORDER BY distance_meters ASC;

-- =============================================================================
-- AQ5: Media Completeness & Orphaned Image Asset Audit
-- Purpose: (A) Measure photo coverage by category; (B) List locations lacking
--          photos; (C) Identify staged unbound images in the image pool.
-- =============================================================================

-- AQ5A: Photo coverage percentage by category
SELECT
    c.name AS category_name,
    COUNT(DISTINCT l.id) AS total_locations,
    COUNT(DISTINCT il.location_id) AS locations_with_images,
    COUNT(DISTINCT l.id) - COUNT(DISTINCT il.location_id) AS missing_image_count,
    ROUND(
        100.0 * COUNT(DISTINCT il.location_id) / NULLIF(COUNT(DISTINCT l.id), 0),
        1
    ) AS photo_coverage_pct
FROM category c
JOIN location l ON l.category_id = c.id
LEFT JOIN image_location il ON il.location_id = l.id
GROUP BY c.id, c.name
ORDER BY photo_coverage_pct ASC, total_locations DESC;

-- AQ5B: Locations without any bound image
SELECT
    l.id AS location_id,
    l.name AS location_name,
    c.name AS category_name
FROM location l
LEFT JOIN category c        ON c.id = l.category_id
LEFT JOIN image_location il ON il.location_id = l.id
WHERE il.id IS NULL
ORDER BY c.name, l.name;

-- AQ5C: Unbound (orphaned/staged) images in the image library
SELECT
    i.id AS image_id,
    i.img_url
FROM image i
LEFT JOIN image_location il ON il.image_id = i.id
WHERE il.id IS NULL
ORDER BY i.id;

-- =============================================================================
-- AQ6: Tag Adoption & Multi-Tag Location Coverage
-- Purpose: Evaluate tag usage across the campus catalog and surface locations
--          enriched with multiple cross-cutting tags.
-- =============================================================================

-- AQ6A: Tag utilization summary
SELECT
    t.id AS tag_id,
    t.name AS tag_name,
    COUNT(tl.location_id) AS tagged_locations,
    ROUND(
        100.0 * COUNT(tl.location_id) / NULLIF((SELECT COUNT(*) FROM location), 0),
        2
    ) AS pct_of_all_locations
FROM tag t
LEFT JOIN tag_location tl ON tl.tag_id = t.id
GROUP BY t.id, t.name
ORDER BY tagged_locations DESC, t.name ASC;

-- AQ6B: Multi-tag locations (locations carrying 2+ tags)
SELECT
    l.id AS location_id,
    l.name AS location_name,
    c.name AS category_name,
    COUNT(tl.tag_id) AS tag_count,
    STRING_AGG(t.name, ', ' ORDER BY t.name) AS assigned_tags
FROM location l
JOIN category c      ON c.id = l.category_id
JOIN tag_location tl ON tl.location_id = l.id
JOIN tag t           ON t.id = tl.tag_id
GROUP BY l.id, l.name, c.name
HAVING COUNT(tl.tag_id) >= 2
ORDER BY tag_count DESC, l.name ASC;

-- =============================================================================
-- AQ7: Academic Building Amenity Accessibility Score (Within 300 Meters)
-- Purpose: Assess how well-served each UP Diliman building is by nearby
--          Food Services, Comfort Rooms, Parking Areas, and Jeepney Stops
--          within a 300-meter walking radius (~4-minute walk).
-- =============================================================================
WITH building_amenities AS (
    SELECT
        b.id AS building_id,
        b.name AS building_name,
        ac.name AS amenity_category,
        a.id AS amenity_id
    FROM location b
    JOIN category bc ON bc.id = b.category_id AND bc.name = 'Buildings'
    JOIN location a  ON a.id <> b.id
    JOIN category ac ON ac.id = a.category_id
                    AND ac.name IN ('Food Services', 'Comfort Rooms', 'Parking Areas', 'Jeepney Stops')
    WHERE (
        6371000.0 * 2.0 * ASIN(
            SQRT(
                POWER(SIN(RADIANS(a.lat - b.lat) / 2.0), 2)
                + COS(RADIANS(b.lat)) * COS(RADIANS(a.lat))
                * POWER(SIN(RADIANS(a.lng - b.lng) / 2.0), 2)
            )
        )
    ) <= 300.0
)
SELECT
    b.name AS building_name,
    COUNT(ba.amenity_id) FILTER (WHERE ba.amenity_category = 'Food Services') AS food_within_300m,
    COUNT(ba.amenity_id) FILTER (WHERE ba.amenity_category = 'Comfort Rooms') AS cr_within_300m,
    COUNT(ba.amenity_id) FILTER (WHERE ba.amenity_category = 'Parking Areas') AS parking_within_300m,
    COUNT(ba.amenity_id) FILTER (WHERE ba.amenity_category = 'Jeepney Stops') AS jeep_within_300m,
    COUNT(ba.amenity_id) AS total_nearby_amenities
FROM location b
JOIN category bc ON bc.id = b.category_id AND bc.name = 'Buildings'
LEFT JOIN building_amenities ba ON ba.building_id = b.id
GROUP BY b.id, b.name
ORDER BY total_nearby_amenities DESC, b.name ASC;

-- =============================================================================
-- AQ8: Monthly Review Activity, Moderation Health & Cumulative Average Rating
-- Purpose: Track review submission velocity, moderation outcomes (published vs.
--          flagged vs. removed), and cumulative rating trends over time.
-- =============================================================================
WITH monthly_stats AS (
    SELECT
        TO_CHAR(created_at AT TIME ZONE 'Asia/Manila', 'YYYY-MM') AS review_month,
        COUNT(*) AS total_submitted,
        COUNT(*) FILTER (WHERE status = 'published') AS published_count,
        COUNT(*) FILTER (WHERE status = 'flagged')   AS flagged_count,
        COUNT(*) FILTER (WHERE status = 'removed')   AS removed_count,
        ROUND(AVG(rating) FILTER (WHERE status = 'published')::NUMERIC, 2) AS monthly_avg_published_rating
    FROM review
    GROUP BY TO_CHAR(created_at AT TIME ZONE 'Asia/Manila', 'YYYY-MM')
)
SELECT
    review_month,
    total_submitted,
    published_count,
    flagged_count,
    removed_count,
    monthly_avg_published_rating,
    SUM(published_count) OVER (ORDER BY review_month) AS cumulative_published_reviews
FROM monthly_stats
ORDER BY review_month ASC;
