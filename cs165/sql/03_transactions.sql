-- =============================================================================
-- Diskover++ (UP Diliman Campus Map) — CS 165 Mini Project
-- File: 03_transactions.sql
-- Target DBMS: PostgreSQL 16+
-- Description:
--   ACID transaction demonstrations (INSERT, UPDATE, DELETE, SAVEPOINT/ROLLBACK)
--   directly mapped to Diskover++'s functional specifications and Django REST
--   Framework endpoints (backend/diskover_api/views.py & frontend reviews).
-- =============================================================================

SET search_path TO diskover_cs165, public;

-- =============================================================================
-- TX1 (INSERT): Atomic Provisioning of a New Campus Building + Subarea + Tags + Images
-- Functional Spec: Admin Location Creation (POST /diskover_api/admin/locations/
--                  + PATCH /diskover_api/admin/locations/images/<id>/)
-- =============================================================================
BEGIN;

-- 1a. Insert a new academic building: UP Diliman Dept. of Computer Science (AECH)
INSERT INTO location (id, name, description, more_info, lat, lng, url, category_id)
VALUES (
    900,
    'Alumni Engineers Centennial Hall (AECH / DCS)',
    'Houses the Department of Computer Science (DCS) and engineering research laboratories in UP Diliman.',
    'Located along Velasquez Street in the Engineering Complex, beside EEEI. Accessible via Ikot and Toki jeepney routes.',
    14.6489100,
    121.0685600,
    'alumni-engineers-centennial-hall-aech',
    1  -- Buildings
);

-- 1b. Insert an interior room and link it as a subarea of AECH
INSERT INTO location (id, name, description, more_info, lat, lng, url, category_id)
VALUES (
    901,
    'DCS Lecture Room 304',
    'Air-conditioned computer science lecture room equipped with dual projectors and whiteboard.',
    'Located on the 3rd floor of the Alumni Engineers Centennial Hall (AECH).',
    14.6489100,
    121.0685600,
    'dcs-lecture-room-304',
    2  -- Rooms
);

INSERT INTO subarea (sub_id, building_id)
VALUES (901, 900);

-- 1c. Bind tags to the new building and room (M:N tag_location)
INSERT INTO tag_location (tag_id, location_id)
VALUES
    (1, 900),  -- College Buildings -> AECH
    (5, 901),  -- Air-Conditioned   -> DCS Lecture Room 304
    (6, 901);  -- Study Space       -> DCS Lecture Room 304

-- 1d. Register newly uploaded photos and bind them via image_location
INSERT INTO image (id, img_url)
VALUES
    (900, 'aech-dcs-facade.jpg'),
    (901, 'dcs-room-304.jpg');

INSERT INTO image_location (image_id, location_id)
VALUES
    (900, 900),
    (901, 901);

-- Verify the newly provisioned building, its subarea, tags, and images
SELECT
    l.id,
    l.name AS location_name,
    c.name AS category,
    parent.name AS parent_building,
    COUNT(DISTINCT tl.tag_id) AS tag_count,
    COUNT(DISTINCT il.image_id) AS image_count
FROM location l
LEFT JOIN category c        ON c.id = l.category_id
LEFT JOIN subarea s         ON s.sub_id = l.id
LEFT JOIN location parent   ON parent.id = s.building_id
LEFT JOIN tag_location tl   ON tl.location_id = l.id
LEFT JOIN image_location il ON il.location_id = l.id
WHERE l.id IN (900, 901)
GROUP BY l.id, l.name, c.name, parent.name
ORDER BY l.id;

-- Synchronize identity sequences after explicit ID inserts (mirrors reset_id_sequence in models.py)
SELECT setval(pg_get_serial_sequence('diskover_cs165.location', 'id'), COALESCE((SELECT MAX(id) FROM location), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.image',    'id'), COALESCE((SELECT MAX(id) FROM image), 1));

COMMIT;

-- =============================================================================
-- TX2 (INSERT): Visitor Review Submission & Rating Summary Refresh
-- Functional Spec: Location Reviews Module (frontend/src/components/details/ReviewForm.vue)
-- =============================================================================
BEGIN;

INSERT INTO review (location_id, author_name, rating, title, comment, status, created_at, updated_at)
VALUES (
    900,
    'Elena',
    5,
    'Modern CS labs and clear signage',
    'Easy to locate from Velasquez St. and the subarea room directory helped me find Room 304 quickly.',
    'published',
    '2026-03-29 10:15:00+08',
    '2026-03-29 10:15:00+08'
);

-- Verify updated review summary for AECH
SELECT
    l.name,
    COUNT(r.id) AS published_reviews,
    ROUND(AVG(r.rating)::NUMERIC, 2) AS avg_rating
FROM location l
JOIN review r ON r.location_id = l.id
WHERE l.id = 900 AND r.status = 'published'
GROUP BY l.id, l.name;

COMMIT;

-- =============================================================================
-- TX3 (UPDATE): Repair Orphan Subarea, Update Location Info & Replace Tags
-- Functional Spec: Admin Location Partial Update (PATCH /diskover_api/admin/locations/<id>/)
-- =============================================================================
BEGIN;

-- 3a. Repair the real-world unassigned subarea anomaly from EndGame.sql:
--     Assign CHE Room E (sub_id = 48) to College of Home Economics Gusali 2 (id = 2)
UPDATE subarea
SET building_id = 2
WHERE sub_id = 48
  AND building_id IS NULL;

-- 3b. Update Palma Hall (id = 15) description/more_info and atomically replace its tags
UPDATE location
SET more_info = 'Palma Hall is located along the Roxas Ave. segment of the Academic Oval. All campus jeepney routes (Ikot, Toki, Katipunan, PHILCOA, SM North) stop nearby.'
WHERE id = 15;

DELETE FROM tag_location
WHERE location_id = 15;

INSERT INTO tag_location (tag_id, location_id)
VALUES
    (1, 15),  -- College Buildings
    (3, 15),  -- Academic Oval
    (6, 15);  -- Study Space

-- Verify both updates
SELECT s.sub_id, sub_loc.name AS subarea_name, bld_loc.name AS assigned_building
FROM subarea s
JOIN location sub_loc ON sub_loc.id = s.sub_id
JOIN location bld_loc ON bld_loc.id = s.building_id
WHERE s.sub_id = 48;

SELECT l.name, STRING_AGG(t.name, ', ' ORDER BY t.name) AS updated_tags
FROM location l
JOIN tag_location tl ON tl.location_id = l.id
JOIN tag t           ON t.id = tl.tag_id
WHERE l.id = 15
GROUP BY l.id, l.name;

COMMIT;

-- =============================================================================
-- TX4 (UPDATE): Bind Existing Image to Photo-less Location & Moderate Flagged Review
-- Functional Spec: Admin Image Binding (PATCH /diskover_api/admin/locations/images/<id>/)
--                  + Admin Review Moderation
-- =============================================================================
BEGIN;

-- 4a. Upload a photo for LAW 203 (location_id = 83, which previously had 0 images)
--     and bind an existing staged image (id = 45, math_parking_1.JPG) to MBAn (id = 4)
INSERT INTO image (id, img_url)
VALUES (902, 'law-203-classroom.jpg');

INSERT INTO image_location (image_id, location_id)
VALUES
    (902, 83),  -- LAW 203 now has an image
    (45,  4);   -- Reclaim previously unbound image math_parking_1.JPG for MBAn

-- 4b. Moderator (auth_user.id = 3, 'review_mod') removes flagged spam review (id = 18)
UPDATE review
SET status       = 'removed',
    moderated_by = 3,
    updated_at   = '2026-03-29 11:00:00+08'
WHERE id = 18
  AND status = 'flagged';

-- Verify moderation audit trail
SELECT r.id, l.name AS location_name, r.author_name, r.status, u.username AS moderated_by_user, r.updated_at
FROM review r
JOIN location l  ON l.id = r.location_id
JOIN auth_user u ON u.id = r.moderated_by
WHERE r.id = 18;

SELECT setval(pg_get_serial_sequence('diskover_cs165.image', 'id'), COALESCE((SELECT MAX(id) FROM image), 1));

COMMIT;

-- =============================================================================
-- TX5 (DELETE): Referential Integrity Actions — ON DELETE SET NULL vs ON DELETE CASCADE
-- Functional Spec: Category Deletion (DELETE /diskover_api/admin/categories/<id>/),
--                  Image Deletion    (DELETE /diskover_api/admin/images/<id>/),
--                  Location Deletion (DELETE /diskover_api/admin/locations/<id>/)
-- =============================================================================
BEGIN;

-- Setup temporary test records so permanent UP Diliman data remains intact
INSERT INTO category (id, name, image, url, marker, route_marker, route_color)
VALUES (99, 'Temporary Event Venues', 'temp.jpg', 'temp-venues', 'defaultIcon.png', 'defaultRouteIcon.png', '#7B1113');

INSERT INTO location (id, name, description, more_info, lat, lng, url, category_id)
VALUES
    (990, 'UP Fair Sunken Garden Stage', 'Temporary annual campus concert venue.', 'Located at Sunken Garden.', 14.6542000, 121.0715000, 'up-fair-stage', 99),
    (991, 'UP Fair Medical Tent',        'First-aid subarea inside event zone.', 'East side of stage.',       14.6542500, 121.0715500, 'up-fair-med-tent', 99);

INSERT INTO subarea (sub_id, building_id) VALUES (991, 990);
INSERT INTO image (id, img_url) VALUES (990, 'up-fair-stage.jpg'), (991, 'up-fair-tent.jpg');
INSERT INTO image_location (image_id, location_id) VALUES (990, 990), (991, 990);
INSERT INTO tag_location (tag_id, location_id) VALUES (2, 990);
INSERT INTO review (location_id, author_name, rating, title, comment, created_at, updated_at)
VALUES (990, 'TempVisitor', 5, 'Great setup', 'Easy to navigate.', '2026-03-29 18:00:00+08', '2026-03-29 18:00:00+08');

-- 5a. DELETE Category 99 -> ON DELETE SET NULL preserves locations 990 & 991 with category_id = NULL
DELETE FROM category WHERE id = 99;

SELECT id, name, category_id
FROM location
WHERE id IN (990, 991)
ORDER BY id;

-- 5b. DELETE Image 991 -> ON DELETE CASCADE deletes its image_location row, keeping Location 990 intact
DELETE FROM image WHERE id = 991;

SELECT image_id, location_id
FROM image_location
WHERE location_id = 990;

-- 5c. DELETE Location 990 -> ON DELETE CASCADE cleans up subarea (991->990), image_location (990->990),
--     tag_location (2->990), and review rows referencing 990; then clean up leftover standalone records
DELETE FROM location WHERE id = 990;
DELETE FROM location WHERE id = 991;
DELETE FROM image    WHERE id = 990;

-- Confirm zero orphaned child rows remain
SELECT
    (SELECT COUNT(*) FROM subarea        WHERE sub_id IN (990, 991) OR building_id = 990) AS remaining_subareas,
    (SELECT COUNT(*) FROM image_location WHERE location_id IN (990, 991))                 AS remaining_img_links,
    (SELECT COUNT(*) FROM tag_location   WHERE location_id IN (990, 991))                 AS remaining_tag_links,
    (SELECT COUNT(*) FROM review         WHERE location_id IN (990, 991))                 AS remaining_reviews;

COMMIT;

-- =============================================================================
-- TX6 (ROLLBACK / CONSTRAINT ENFORCEMENT):
--   Demonstrates DBMS-enforced business rules via DO blocks (PostgreSQL) so the
--   script verifies every CHECK and UNIQUE constraint rejects invalid writes
--   without aborting the overall transaction.
-- =============================================================================
BEGIN;

DO $$
BEGIN
    -- Test 6a: Reject out-of-range review rating (rating = 6 violates ck_review_rating_range)
    BEGIN
        INSERT INTO review (location_id, author_name, rating, comment)
        VALUES (1, 'InvalidTester', 6, 'Should fail CHECK rating BETWEEN 1 AND 5.');
        RAISE EXCEPTION 'Expected ck_review_rating_range failure did not occur!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] ck_review_rating_range rejected rating=6';
    END;

    -- Test 6b: Reject invalid geographic latitude (lat = 95.5 violates ck_location_lat_range)
    BEGIN
        INSERT INTO location (name, lat, lng, category_id)
        VALUES ('Invalid Lat Pin', 95.5, 121.06, 1);
        RAISE EXCEPTION 'Expected ck_location_lat_range failure did not occur!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] ck_location_lat_range rejected lat=95.5';
    END;

    -- Test 6c: Reject self-referencing subarea (sub_id = building_id violates ck_subarea_not_self)
    BEGIN
        INSERT INTO subarea (sub_id, building_id) VALUES (1, 1);
        RAISE EXCEPTION 'Expected ck_subarea_not_self failure did not occur!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] ck_subarea_not_self rejected sub_id = building_id (1, 1)';
    END;

    -- Test 6d: Reject invalid route_color format ('maroon' violates ck_category_route_color_hex)
    BEGIN
        INSERT INTO category (name, route_color) VALUES ('Bad Color Cat', 'maroon');
        RAISE EXCEPTION 'Expected ck_category_route_color_hex failure did not occur!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] ck_category_route_color_hex rejected non-hex color';
    END;

    -- Test 6e: Reject duplicate tag assignment ((1, 1) violates uq_tag_location_pair)
    BEGIN
        INSERT INTO tag_location (tag_id, location_id) VALUES (1, 1);
        RAISE EXCEPTION 'Expected uq_tag_location_pair failure did not occur!';
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE '[PASS] uq_tag_location_pair rejected duplicate (tag_id=1, location_id=1)';
    END;
END $$;

ROLLBACK;
