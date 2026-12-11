-- =============================================================================
-- Diskover++ (UP Diliman Campus Map) — CS 165 Mini Project
-- File: 02_sample_data.sql
-- Target DBMS: PostgreSQL 16+
-- Description:
--   Curated, anonymized sample dataset derived directly from the repository's
--   UP Diliman snapshot (backend/EndGame.sql — 890 locations, 995 images,
--   597 subareas) plus realistic review records matching frontend/src/services/reviews.ts.
--   Administrator credentials and email addresses are anonymized for security.
-- =============================================================================

BEGIN;

SET search_path TO diskover_cs165, public;

-- -----------------------------------------------------------------------------
-- 1. CATEGORY (All 9 categories from backend/EndGame.sql)
-- -----------------------------------------------------------------------------
INSERT INTO category (id, name, image, url, marker, route_marker, route_color) VALUES
    (1, 'Buildings', 'college.jpg', 'college-buildings', 'schoolIcon.png', 'schoolRouteIcon.png', '#1E90FF'),
    (2, 'Rooms', 'room.jpg', 'rooms', 'schoolIcon.png', 'schoolRouteIcon.png', '#1E90FF'),
    (3, 'Food Services', 'food.jpg', 'food-service', 'foodIcon.png', 'foodRouteIcon.png', '#B22222'),
    (4, 'Parking Areas', 'parking.jpg', 'parking-lots', 'parkingIcon.png', 'parkingRouteIcon.png', '#800080'),
    (5, 'Comfort Rooms', 'toilet.jpg', 'comfort-rooms', 'toiletIcon.png', 'toiletIcon.png', '#FF7F50'),
    (6, 'Jeepney Stops', 'jeepstop.jpg', 'jeepney-stops', 'jeepstopIcon.png', 'jeepstopRouteIcon.png', '#B22222'),
    (7, 'Entrances/Exits', NULL, NULL, NULL, NULL, NULL),
    (8, 'Landmarks', NULL, NULL, NULL, NULL, NULL),
    (9, 'Offices/Facilities', NULL, NULL, NULL, NULL, NULL);

-- -----------------------------------------------------------------------------
-- 2. AUTH_USER (Anonymized admin accounts for CS 165 demo & moderation audit)
--    Note: Password hashes are synthetic placeholders, never production hashes.
-- -----------------------------------------------------------------------------
INSERT INTO auth_user (id, username, password, first_name, last_name, email, is_superuser, is_staff, is_active, date_joined, last_login) VALUES
    (1, 'admin_lead',   'pbkdf2_sha256$600000$demoSalt01$ANONYMIZED_HASH_LEAD_ADMIN_001',   'Alex',  'Santos', 'admin.lead@example.edu.ph',   TRUE,  TRUE,  TRUE, '2025-08-15 09:00:00+08', '2026-03-20 14:22:10+08'),
    (2, 'map_curator',  'pbkdf2_sha256$600000$demoSalt02$ANONYMIZED_HASH_CURATOR_002',      'Bea',   'Reyes',  'map.curator@example.edu.ph',  FALSE, TRUE,  TRUE, '2025-09-01 10:30:00+08', '2026-03-25 11:05:45+08'),
    (3, 'review_mod',   'pbkdf2_sha256$600000$demoSalt03$ANONYMIZED_HASH_MODERATOR_003',    'Carlo', 'Cruz',   'review.mod@example.edu.ph',   FALSE, TRUE,  TRUE, '2026-01-10 08:15:00+08', '2026-03-28 16:40:00+08');

-- -----------------------------------------------------------------------------
-- 3. LOCATION (36 authentic UP Diliman locations from backend/EndGame.sql
--              + 1 Landmark record to illustrate Category 8 usage)
-- -----------------------------------------------------------------------------
INSERT INTO location (id, name, description, more_info, lat, lng, url, category_id) VALUES
    (1, 'College of Arts and Letters (CAL)', 'The University of the Philippines College of Arts and Letters (CAL) in Diliman, Quezon City was established in 1983, as a result of a three-way split of the College of Arts and Sciences (CAS) for reasons of administrative efficiency. It originated from the College of Philosophy, Science and Letters established in U.P. in 1910. A year later, it was renamed College of Liberal Arts and Sciences. It offered degrees in the humanities, social sciences and natural sciences and serviced the General Education Program.', 'CAL is located close to the Roxas Avenue segment of the Academic Oval. The building can be seen between Vargas Museum and the now-demolished Bulwagang Rizal. All jeepney routes except Ikot can drop you off at a waiting shed a minute''s walk away from College of Arts and Letters.', 14.6526833, 121.0673830, 'college-of-arts-and-letters', 1),
    (2, 'College of Home Economics Gusali 2 (CHE)', 'The College of Home Economics (CHE) was established by the Board of Regents on July 27, 1961. It emanated from the Department of Home Economics in the College of Education where the discipline was officially recognized on November 12, 1921, 40 years before the College was established. Gusali 2 (or Alonso Hall Annex) houses a few of the college''s rooms.', 'The building is situated along Ma. Regidor St. The only jeepneys that can take drop you off here are the ones of the Toki route.', 14.6518698, 121.0721510, 'college-of-home-economics-gusali-2', 1),
    (3, 'UP School of Economics (SE)', 'The University of the Philippines School of Economics (UPSE) provides instruction leading to undergraduate and graduate degrees in economics. It is housed by Encarnacion Hall, named after Jose Encarnacion Jr. the National Scientist who developed the economics profession in the Philippines and served as the college''s dean for 20 years (1974-1994).', 'UPSE is located at the far end of the Academic Oval (side closer to Katipunan Ave.) near F. Ma. Guerrero St.. Any jeepney ride can take you here, however,  more often than not, the UP Campus - Katipunan route does not pass by this building.', 14.6558695, 121.0736390, 'up-school-of-economics', 1),
    (4, 'Institute of Mathematics Annex (MBAn)', 'Formerly known as the Department of Mathematics, the Institute is the largest institute in the University of the Philippines System. It nurtures about 300 undergraduate and 200 graduate students, and handles all the mathematics courses of some 5000 undergraduate students in UP Diliman.', 'The Institute of Mathematics'' annex building can is located within the National Science Complex, just beside the institute''s main building, along C.P. Garcia Ave. Toki jeepneys have a stop at a waiting shed just outside the building''s parking lot.', 14.6485672, 121.0719380, 'institute-of-mathematics-annex', 1),
    (5, 'CAL 309', 'This room has a seating capacity of 40 people. An air-conditioning system, a whiteboard, and a projector can be found inside.', 'Located on the 3rd floor of the College of Arts and Letters building.', 14.6526833, 121.0673830, 'cal-309', 2),
    (6, 'Bocobo Hall (Law Center) (BOC)', 'Bocobo Hall houses the University of the Philippines Law Center and stands adjacent to Malcolm Hall. The Law Center was established in 1964 as an agency attached to the College of Law for the purpose of continuing legal education programs, as well as legal and research publications.', 'Bocobo Hall is situated behind Malcolm Hall, bounded by F. Ma. Guerrero St. and Magsaysay Ave.. All jeeps can stop across the building.', 14.6569996, 121.0719990, 'bocobo-hall-(law-center)-(boc)', 1),
    (10, 'Melchor Hall (MH) (College of Engineering)', 'Melchor Hall houses the College of Engineering which is the largest degree-granting unit in the UP Diliman Campus in terms of student population. It is named after Alejandro Melchor, a renowned Filipino civil engineer and mathematician.', 'One can find Melchor Hall between Osmena Avenue (main entrance) and Magsaysay Avenue (rear entrance), and bounded by A. Roces St. on its right side. All jeepney routes except Ikot stop across Melchor Hall.', 14.6566000, 121.0700000, 'melchor-hall-(mh)-(college-of-engineering)', 1),
    (11, 'Malcolm Hall (LAW) (College of Law)', 'The main offices and classrooms of the College of Law are located inside Malcolm Hall within the U.P. Diliman Campus. The UP College of Law was among the first seven Colleges established after the foundation of the University of the Philippines on June 18, 1908 through Act No. 1870 of the Philippine Assembly.', 'Malcolm Hall is situated on the block bounded by Osmena Avenue (along the Academic Oval) and F. Ma. Guerrero Street. All jeepneys within the campus stop at a waiting shed nearby, however, the UP Campus - Katipunan route may sometimes not pass by this building at all.', 14.6566200, 121.0721050, 'malcolm-hall-(law)-(college-of-law)', 1),
    (15, 'Palma Hall (PH)', 'Palma Hall houses the College of Social Science and Philosophy. Palma Hall, popularly known as AS (Arts and Sciences), is where most General Education subjects are taught so almost all students in UP get to have a class or two in this building. It is named after Rafael Palma, former president of UP and a journalist who supported liberalism and academic freedom', 'Palma Hall is located along the Roxas Ave. segment of the Academic Oval. All jeepneys within the campus can stop by Palma Hall.', 14.6534767, 121.0698930, 'palma-hall', 1),
    (19, 'CAL 201', 'This room has a seating capacity of 50 people. An air-conditioning system, a whiteboard, and a projector can be found inside.', 'Located on the 2nd floor of the College of Arts and Letters building.', 14.6526833, 121.0673830, 'cal-201', 2),
    (48, 'CHE Room E', 'This room has a seating capacity of 60 people. A whiteboard and air-conditioning systems can be found inside.', 'Located once down the stairs outside CHE Gusali 2.', 14.6518698, 121.0721510, 'che-room-e', 2),
    (62, 'SE 123', 'This room has a seating capacity of 50 people. A whiteboard, a projector, and air-conditioning systems can be found inside.', 'Located on the 1st floor of the UPSE building (Encarnacion Hall).', 14.6558695, 121.0736390, 'se-123', 2),
    (63, 'SE Auditorium', 'This room has a seating capacity of 150 people. A whiteboard, a projector, and air-conditioning systems can be found inside.', 'Located on the nth floor of the UPSE building (Encarnacion Hall).', 14.6558695, 121.0736390, 'se-auditorium', 2),
    (66, 'CAL Library', 'Library of College of Arts and Letters', 'On the first floor of CAL, before the main entrance.', 14.6527004, 121.0670010, 'cal-library', 2),
    (83, 'LAW 203', 'This room has a seating capacity of 30 people. A whiteboard and air-conditioning systems can be found inside.', 'Located on the 2nd floor of Malcolm Hall.', 14.6566238, 121.0720900, 'law-203', 2),
    (103, 'MB 301', 'This room has a seating capacity of 40 people. A chalkboard and electric fans can be found inside.', 'Located on the 3rd floor of the Institute of Math Main Building.', 14.6485882, 121.0713880, 'mb-301', 2),
    (104, 'MB 302', 'This room has a seating capacity of 40 people. A chalkboard and electric fans can be found inside.', 'Located on the 3rd floor of the Institute of Math Main Building.', 14.6485882, 121.0713880, 'mb-302', 2),
    (189, 'ASCAL Food Kiosks', 'These are small food kiosks built on the elevated land along ASCAL. They serve short-order snacks such as sandwiches, street food, and pancit canton.', 'Located along ASCAL (segment of A. Roces St. in between Palma Hall and Bulwagang Rizal).', 14.6528254, 121.0685880, 'ascal-food-kiosks', 3),
    (190, 'Glorias Cafe', 'A cafeteria located in Melchor Hall. They serve anywhere from snacks to full meals.', 'Located on the ground floor in the rightmost side of Melchor Hall.', 14.6564999, 121.0687790, 'glorias-cafe', 3),
    (193, 'Area 2', 'Area 2 serves an assortment of various food that everyone would be sure to choose from no matter their taste. The area is a staple spot for many goers around the university. There are at least 15 different eateries translating to at least 15 different menus to choose from, with all of them set at reasonable, if not very affordable, prices.', 'The food service establishments are located along Jose P. Laurel and neighbouring streets, by the intersection of A. Roces. St. and Laurel Ave.. All jeepney routes can stop by two sheds that are a minute''s walk from the location.', 14.6596479, 121.0677640, 'area-2-food', 3),
    (194, 'CASAA Food Court', 'After burning down a few years back, CASAA has set up a temporary food court close to its original home. They serve many types of food here from different food stalls.', 'CASAA is located by Quirino Ave. across Sampaguita Residence Hall, in the block enclosed by the Fernandez and Africa Streets.', 14.6527500, 121.0713420, 'casaa-temp-food', 3),
    (201, 'PH Parking Lot 1', 'A parking lot in front of Palma Hall. Has space for more or less 30 cars.', 'Located in front of Palma Hall.', 14.6539030, 121.0697630, 'ph-parking-lot-1', 4),
    (203, 'CAL Parking Lot 1', 'A parking lot near the College of Arts and Letters.', 'Located behind (then-) Bulwagang Rizal, near the CAL building.', 14.6530256, 121.0680240, 'cal-parking-lot', 4),
    (224, 'Institute of Biology Parking Lot', 'A parking lot that can accommodate no more than 30 sedan-sized vehicles.', 'Located in front of the Institute of Biology, within the National Science Complex.', 14.6503735, 121.0708080, 'bio-parking', 4),
    (238, 'Palma Hall Toilets (Males)', 'Comfort rooms for males in Palma Hall.', 'At the left wing of every floor or Palma Hall (except for the 4th), a comfort room for males is available.', 14.6534691, 121.0692900, 'palma-hall-toilets-(males)', 5),
    (242, 'Encarnacion Hall Comfort Rooms', 'Comfort rooms in UPSE (Encarnacion Hall).', 'Inside Encarnacion Hall. Comfort rooms are available for both sexes.', 14.6558752, 121.0737690, 'encarnacion-hall-comfort-rooms', 5),
    (243, 'Melchor Hall Comfort Rooms (Right Wing)', 'At the right wing of Melchor Hall, in every floor, there are comfort rooms for both sexes.', 'Right wing of all Melchor Hall levels.', 14.6564894, 121.0690000, 'melchor-hall-comfort-rooms-(right-wing)', 5),
    (252, 'Area 2 Jeepney Stop', 'Jeepney stop for Ikot, Katipunan, PHILCOA, Pantranco and SM North EDSA routes.', 'It is located outside All UP Worker''s Union.', 14.6594343, 121.0687640, 'area-2-jeepney-stop', 6),
    (254, 'University Avenue Jeepney Stop 1', 'Jeepney stop for PHILCOA, Pantranco and SM North EDSA routes.', 'It is located on the University Avenue.', 14.6546717, 121.0621410, 'univ-ave-1-jeepney-stop', 6),
    (257, 'CAL Jeepney Stop', 'Jeepney stop for all routes that go into UP Diliman.', 'It is located across Vidal A. Tan Hall.', 14.6524334, 121.0679630, 'cal-jeepney-stop', 6),
    (310, 'Institute of Mathematics Main Building (MB)', 'Formerly known as the Department of Mathematics, the Institute is the largest institute in the University of the Philippines System. It nurtures about 300 undergraduate and 200 graduate students, and handles all the mathematics courses of some 5000 undergraduate students in UP Diliman.', 'The Institute of Mathematics'' main building can be located within the National Science Complex, along C.P. Garcia Ave. Toki jeepneys have a stop at a waiting shed just outside the building''s parking lot. The building has two entrances, one at the side of the building next to the cafeteria, and a larger entrance at the side of the building facing C.P. Garcia.', 14.6485996, 121.0709990, 'institute-of-mathematics-main-building-(mb)', 1),
    (348, 'EEE 428', 'EEE 428 is the Electric Power Instructional Laboratory', 'Located on the 4th floor of EEEi', 14.6496000, 121.0690000, 'eee-428', 2),
    (351, 'Law Center Comfort Rooms', 'Comfort rooms in Law Center, Bocobo Hall.', 'There are male and female comfort rooms on the left and right sides on the first two floors. On the third floor turning right from the stairs, the comfort rooms are on the right side.', 14.6569996, 121.0719990, 'law-center-comfort-rooms', 5),
    (381, 'Quezon Hall', 'Aside from being the home the Oblation, the Quezon Hall is the front-most building of the university from the University Avenue. It houses many of the administrative offices for the entire university. - iskWiki!', 'It''s right behind the Oblation', 14.6548996, 121.0650020, 'quezon-hall', 1),
    (438, 'Electrical and Electronics Engineering Institute (EEEI)', 'The Electrical and Electronics Engineering Institute is part of the College of Engineering. EEEI is highly committed to produce a critical mass of highly-skilled electrical and electronics engineers who are equipped to solve today''s technological problems and who would serve as forefronts of the country''s push for technological competitiveness. The Institute is organized into 13 research laboratories, each with a specific line of research interest.', 'Located on Velasquez Street. An Ikot or a Toki jeep will pass this building.', 14.6496258, 121.0686420, 'electrical-and-electronics-engineering-institute-(eeei)', 1),
    (582, 'EEE 126', 'EEE 126 is the Motor Drives Instructional Laboratory', 'Located on the 1st floor of EEEi', 14.6496000, 121.0690000, 'eee-126', 2),
    (891, 'Oblation Statue (Quezon Hall Plaza)', 'Iconic bronze statue by National Artist Guillermo Tolentino symbolizing selfless offering to the nation; serves as the default map origin in Diskover++.', 'Located directly in front of Quezon Hall at the entrance of University Avenue. Accessible via PHILCOA, Pantranco, and SM North EDSA jeepneys.', 14.6550041, 121.0642820, 'oblation-statue', 8);

-- -----------------------------------------------------------------------------
-- 4. SUBAREA (12 hierarchical room/CR-to-building links from backend/EndGame.sql)
--    Includes sub_id=48 (CHE Room E) with NULL building_id to mirror the
--    real-world unassigned subarea anomaly discovered in EndGame.sql.
-- -----------------------------------------------------------------------------
INSERT INTO subarea (sub_id, building_id) VALUES
    (5, 1),
    (19, 1),
    (48, NULL),
    (62, 3),
    (63, 3),
    (66, 1),
    (83, 11),
    (103, 310),
    (104, 310),
    (348, 438),
    (351, 6),
    (582, 438);

-- -----------------------------------------------------------------------------
-- 5. IMAGE (44 location-bound images + 2 real unbound staged images from EndGame.sql)
-- -----------------------------------------------------------------------------
INSERT INTO image (id, img_url) VALUES
    (4, 'ascal-food-kiosks.jpg'),
    (6, 'cal-201.JPG'),
    (10, 'cal-309.JPG'),
    (15, 'cal-parking-lot.jpg'),
    (20, 'che-room-e.JPG'),
    (21, 'college-of-arts-and-letters.jpg'),
    (22, 'college-of-home-economics-gusali-2.jpg'),
    (24, 'encarnacion-toilet.jpg'),
    (33, 'glorias-cafe.jpg'),
    (44, 'institute-of-mathematics-annex.jpg'),
    (45, 'math_parking_1.JPG'),
    (54, 'mb-301.jpg'),
    (55, 'mb-302.jpg'),
    (85, 'melchor-hall-right-toilet.jpg'),
    (142, 'ph-parking-lot-1.jpg'),
    (145, 'palma-hall-male-toilet.jpg'),
    (151, 'se-auditorium.JPG'),
    (169, 'up-school-of-economics.jpg'),
    (180, 'palma-hall.jpg'),
    (199, 'institute_of_biology_parking.JPG'),
    (209, 'Area 2.jpg'),
    (218, 'ASCAL.jpg'),
    (227, 'malcolm-hall.jpg'),
    (228, 'melchor-hall.jpg'),
    (240, 'Univ Ave 1.jpg'),
    (242, 'area_2_1.jpg'),
    (243, 'area_2_2.jpg'),
    (244, 'area_2_3.jpg'),
    (245, 'casaa.jpg'),
    (256, 'nismed_cafeteria.JPG'),
    (287, 'institute-of-mathematics-main-building.jpg'),
    (296, 'bocobo-hall.JPG'),
    (323, 'law-1-cr.jpg'),
    (324, 'law-2-cr.jpg'),
    (325, 'law-3-cr.jpg'),
    (394, 'electrical-and-electronics-engineering-institute-a.jpg'),
    (395, 'electrical-and-electronics-engineering-institute-b.jpg'),
    (420, 'archi_parking_5.jpg'),
    (486, 'casaa_interior.jpg'),
    (487, 'casaa_zoo_2.jpg'),
    (568, 'cal-library.jpg'),
    (641, 'quezon_sign.jpg'),
    (642, 'econ_123_1.jpg'),
    (643, 'econ_123_2.jpg'),
    (663, 'eee_126.jpg'),
    (722, 'eee_428.jpg');

-- -----------------------------------------------------------------------------
-- 6. IMAGE_LOCATION (M:N bindings from backend/EndGame.sql)
--    Note: Location 83 (LAW 203) and 891 (Oblation Statue) have no bound images;
--          Images 45 and 256 are intentionally unbound to test media audits.
-- -----------------------------------------------------------------------------
INSERT INTO image_location (id, image_id, location_id) VALUES
    (4, 4, 189),
    (6, 6, 19),
    (10, 10, 5),
    (15, 15, 203),
    (20, 20, 48),
    (21, 21, 1),
    (22, 22, 2),
    (24, 24, 242),
    (33, 33, 190),
    (44, 44, 4),
    (54, 54, 103),
    (55, 55, 104),
    (85, 85, 243),
    (142, 142, 201),
    (145, 145, 238),
    (151, 151, 63),
    (169, 169, 3),
    (180, 180, 15),
    (199, 199, 224),
    (209, 209, 252),
    (218, 218, 257),
    (227, 227, 11),
    (228, 228, 10),
    (240, 240, 254),
    (242, 242, 193),
    (243, 243, 193),
    (244, 244, 193),
    (245, 245, 194),
    (287, 287, 310),
    (296, 296, 6),
    (323, 323, 351),
    (324, 324, 351),
    (325, 325, 351),
    (394, 394, 438),
    (395, 395, 438),
    (420, 420, 203),
    (486, 486, 194),
    (487, 487, 194),
    (568, 568, 66),
    (641, 641, 381),
    (642, 642, 62),
    (643, 643, 62),
    (663, 663, 582),
    (722, 722, 348);

-- -----------------------------------------------------------------------------
-- 7. TAG (2 original tags from EndGame.sql + 4 practical UP Diliman campus tags)
-- -----------------------------------------------------------------------------
INSERT INTO tag (id, name) VALUES
    (1, 'College Buildings'),
    (2, 'Businesses'),
    (3, 'Academic Oval'),
    (4, 'National Science Complex'),
    (5, 'Air-Conditioned'),
    (6, 'Study Space');

-- -----------------------------------------------------------------------------
-- 8. TAG_LOCATION (Original tag_location row id=1 plus representative campus tags)
-- -----------------------------------------------------------------------------
INSERT INTO tag_location (id, tag_id, location_id) VALUES
    (1,  1, 2),    -- CHE Gusali 2 -> College Buildings (exact row from EndGame.sql)
    (2,  1, 1),    -- CAL -> College Buildings
    (3,  3, 1),    -- CAL -> Academic Oval
    (4,  1, 3),    -- UP School of Economics -> College Buildings
    (5,  3, 3),    -- UP School of Economics -> Academic Oval
    (6,  1, 10),   -- Melchor Hall -> College Buildings
    (7,  3, 10),   -- Melchor Hall -> Academic Oval
    (8,  1, 11),   -- Malcolm Hall -> College Buildings
    (9,  3, 11),   -- Malcolm Hall -> Academic Oval
    (10, 1, 15),   -- Palma Hall -> College Buildings
    (11, 3, 15),   -- Palma Hall -> Academic Oval
    (12, 1, 4),    -- Institute of Mathematics Annex -> College Buildings
    (13, 4, 4),    -- Institute of Mathematics Annex -> National Science Complex
    (14, 1, 310),  -- Institute of Mathematics Main -> College Buildings
    (15, 4, 310),  -- Institute of Mathematics Main -> National Science Complex
    (16, 1, 438),  -- EEEI -> College Buildings
    (17, 2, 193),  -- Area 2 -> Businesses
    (18, 2, 194),  -- CASAA Food Court -> Businesses
    (19, 2, 189),  -- ASCAL Food Kiosks -> Businesses
    (20, 5, 5),    -- CAL 309 -> Air-Conditioned
    (21, 5, 19),   -- CAL 201 -> Air-Conditioned
    (22, 6, 66),   -- CAL Library -> Study Space
    (23, 5, 66);   -- CAL Library -> Air-Conditioned

-- -----------------------------------------------------------------------------
-- 9. REVIEW (Seeded from frontend/src/services/reviews.ts + realistic campus reviews)
--    Authors are anonymized first-name/alias display strings matching ReviewForm.vue.
-- -----------------------------------------------------------------------------
INSERT INTO review (id, location_id, author_name, rating, title, comment, status, moderated_by, created_at, updated_at) VALUES
    -- Seeded reviews aligned with frontend/src/services/reviews.ts (locations 1 & 2)
    (1,  1,   'Mika',   5, 'Easy to find',              'The map directions were accurate and the place was easy to locate.',                                       'published', NULL, '2026-02-14 09:30:00+08', '2026-02-14 09:30:00+08'),
    (2,  1,   'Paolo',  4, 'Helpful location details',  'The photos and nearby locations made planning my visit easier.',                                           'published', NULL, '2026-02-18 14:15:00+08', '2026-02-18 14:15:00+08'),
    (3,  2,   'Sam',    5, 'Good reference',            'The listing had the information I needed before heading there.',                                           'published', NULL, '2026-02-20 08:45:00+08', '2026-02-20 08:45:00+08'),
    -- Additional realistic UP Diliman campus reviews across categories & months
    (4,  1,   'Jules',  5, 'Great humanities hub',      'Clear room numbering inside CAL and very close to ASCAL food stalls.',                                     'published', NULL, '2026-03-02 11:20:00+08', '2026-03-02 11:20:00+08'),
    (5,  3,   'Dante',  4, 'Quiet study environment',   'Encarnacion Hall is easy to reach from the Academic Oval; rooms are well maintained.',                     'published', NULL, '2026-02-24 13:10:00+08', '2026-02-24 13:10:00+08'),
    (6,  3,   'Trish',  5, 'Helpful subarea list',      'Found SE Auditorium right away using the building subarea panel.',                                         'published', NULL, '2026-03-05 16:00:00+08', '2026-03-05 16:00:00+08'),
    (7,  15,  'Rico',   3, 'Crowded during peak hours', 'Classic UP Diliman landmark, though hallways get busy between 10 AM and 1 PM.',                            'published', NULL, '2026-02-26 10:05:00+08', '2026-02-26 10:05:00+08'),
    (8,  15,  'Nica',   4, 'Central Academic Oval spot','Easy walking distance to CAL, parking lots, and jeepney stops.',                                           'published', NULL, '2026-03-08 15:40:00+08', '2026-03-08 15:40:00+08'),
    (9,  193, 'Gab',    5, 'Best budget meals',         'Huge variety of affordable food stalls; Ikot jeepney stop is right nearby.',                               'published', NULL, '2026-02-28 12:30:00+08', '2026-02-28 12:30:00+08'),
    (10, 193, 'Lia',    5, 'Student favorite',          'Multiple stalls open early and the gallery photos accurately show the street.',                            'published', NULL, '2026-03-10 12:15:00+08', '2026-03-10 12:15:00+08'),
    (11, 193, 'Kenji',  4, 'Busy at lunch',             'Great food choices, just arrive before 11:45 AM to avoid long queues.',                                    'published', NULL, '2026-03-14 11:50:00+08', '2026-03-14 11:50:00+08'),
    (12, 194, 'Bea',    4, 'Convenient near AS',        'Very accessible from Palma Hall and Melchor Hall with shaded seating.',                                    'published', NULL, '2026-03-04 13:00:00+08', '2026-03-04 13:00:00+08'),
    (13, 194, 'Marco',  3, 'Limited seats at noon',     'Good snack options, but seating fills up quickly between classes.',                                        'published', NULL, '2026-03-16 12:45:00+08', '2026-03-16 12:45:00+08'),
    (14, 438, 'Vince',  5, 'Well-mapped labs',          'Having all 60+ EEEI rooms listed as subareas saved me before my first lab class.',                         'published', NULL, '2026-03-12 09:00:00+08', '2026-03-12 09:00:00+08'),
    (15, 438, 'Tessa',  4, 'Modern engineering wing',   'Clean facilities and accurate GPS pin near Velasquez St.',                                                 'published', NULL, '2026-03-19 17:10:00+08', '2026-03-19 17:10:00+08'),
    (16, 310, 'Owen',   4, 'Easy Toki drop-off',        'Toki jeepney route stops right outside the National Science Complex gate.',                                'published', NULL, '2026-03-21 08:30:00+08', '2026-03-21 08:30:00+08'),
    (17, 238, 'Anon1',  2, 'Needs maintenance',         'Water pressure was low on the second floor during afternoon classes.',                                     'published', NULL, '2026-03-22 15:00:00+08', '2026-03-22 15:00:00+08'),
    (18, 193, 'SpamBot',1, 'Promo link',                'Unrelated promotional content flagged for moderator review.',                                              'flagged',   3,    '2026-03-24 22:05:00+08', '2026-03-25 09:00:00+08'),
    (19, 10,  'Ramon',  4, 'Historic Engineering Hall', 'Melchor Hall is straightforward to navigate once you check the wing markers.',                             'published', NULL, '2026-03-26 10:20:00+08', '2026-03-26 10:20:00+08');

-- -----------------------------------------------------------------------------
-- Synchronize identity sequences after explicit ID inserts
-- -----------------------------------------------------------------------------
SELECT setval(pg_get_serial_sequence('diskover_cs165.category',       'id'), COALESCE((SELECT MAX(id) FROM category), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.auth_user',      'id'), COALESCE((SELECT MAX(id) FROM auth_user), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.location',       'id'), COALESCE((SELECT MAX(id) FROM location), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.image',          'id'), COALESCE((SELECT MAX(id) FROM image), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.image_location', 'id'), COALESCE((SELECT MAX(id) FROM image_location), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.tag',            'id'), COALESCE((SELECT MAX(id) FROM tag), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.tag_location',   'id'), COALESCE((SELECT MAX(id) FROM tag_location), 1));
SELECT setval(pg_get_serial_sequence('diskover_cs165.review',         'id'), COALESCE((SELECT MAX(id) FROM review), 1));

COMMIT;
