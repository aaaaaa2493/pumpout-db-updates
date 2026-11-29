-- Iteration 21: recover the published PRO, PRO 2 and Infinity history.
-- Source: https://pumpout.anyhowstep.com/mixes/8/versions (2026-11-28 snapshot).
-- Seize My Day v1.10: https://web.archive.org/web/20190622162258id_/https://piudev.info/infinity-update/?v=4
-- https://youtu.be/qFmI0tag53Q and https://youtu.be/AxJOqnePUQA
-- Apply once after 20: sqlite3 -bail DATABASE < FILE
--
-- The legacy site gives six partial catalogs. Each patch inherits the
-- previous modeled patch; v1.08 has no separate catalog here.
-- https://archive.org/download/piuinfinityupdates/PiUInf%20Instructions.txt
-- v1.10 inherits from v1.09 and keeps its documented changes. The old combined
-- Pre-v1.10 data does not establish dates or membership in a specific patch.
-- A missing list entry is not a removal. First appearances use INSERT or
-- CROSS; already active objects inherit from the PRO lineage. CROSS needs
-- an earlier appearance of the same ID in a separate modeled mix.
-- The archive indexes songs and charts separately; include owners of
-- active local charts.
-- For charts, use INSERT or CROSS at first inclusion, or REVIVE for a
-- documented return. This dates the first modeled event, not an unobserved
-- original release.

BEGIN IMMEDIATE;

-- Low meters used by the recovered PRO-family charts use the standard
-- rating assets, not the unknown-level icons.
WITH icons(mode, level, path) AS (
    VALUES ('D', 1, '/img/rating/D/double_lv01.png'),
           ('HDB', 1, '/img/rating/HDB/half_double_lv01.png'),
           ('R', 1, '/img/rating/R/routine_lv01.png'),
           ('R', 3, '/img/rating/R/routine_lv03.png'),
           ('R', 4, '/img/rating/R/routine_lv04.png'),
           ('R', 8, '/img/rating/R/routine_lv08.png')
)
INSERT INTO rating (modeId, difficultyId, path)
SELECT m.modeId, d.difficultyId, x.path
FROM icons x JOIN mode m ON m.internalAbbreviation = x.mode JOIN difficulty d ON d.value = x.level;

-- These Energizer patterns have NX2 ratings and HIDDEN/ANOTHER/role
-- labels, then lose all three labels in NX Absolute. Restore the hidden
-- NX2 entries. The NX Absolute boundary prevents mainline inheritance;
-- the label log does not separately date the actual chart removal.
-- Pump Out calls their v1.10 appearance a revival; NX2 is outside the
-- Infinity lineage, so the Infinity event is a crossover.
-- https://pumpout.anyhowstep.com/charts/6498 https://pumpout.anyhowstep.com/charts/6499
WITH history(mixTitle, operationTitle) AS (
    VALUES ('NX2 / Next Xenesis', 'INSERT'), ('NX Absolute', 'DELETE')
)
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM history x JOIN mix m ON m.internalTitle = x.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default'
JOIN operation o ON o.internalTitle = x.operationTitle
JOIN chart c ON c.chartId IN (6498,6499) AND c.songId = 128;

-- Work with observations until the whole lineage is linked. Some input
-- rows are full catalog snapshots, not changes. Keep them separate from
-- the persistent event tables until the final event INSERTs.
CREATE TEMP TABLE _chart_rating_input AS SELECT * FROM chartRatingVersion;
CREATE UNIQUE INDEX _chart_rating_input_key ON _chart_rating_input (chartId, versionId);
-- Mix-name badges are no longer chart labels. Keep the original label
-- dictionary IDs: some saved searches still reference them.
CREATE TEMP TABLE _legacy_source_labels AS
SELECT labelId FROM label WHERE internalTitle IN (
    'PRO', 'PRO 2', 'PREMIERE 2', 'PREMIERE 3', 'NEW XENESIS', 'NX 2',
    'FIESTA', 'FIESTA EX', 'FIESTA 2', 'INFINITY'
);
-- Preserve the exact chart sets of these saved label-only searches before
-- removing the legacy badges. Pump Out supports CHART_ID/IN_LIST.
WITH retiredSearches(searchId, labelId) AS (
    VALUES ('a799d6dc13dfb6de6009cbf86aa6b45b', 3),
           ('cba934ca0488723b038fbc02a893844d', 22),
           ('6235cf2965baff260fffbf6bfd2b2b9a', 20),
           ('c497f6fb3d7ae8311a6f0c1b8fdbac13', 25),
           ('5c0f3bf926d1a642d82983e0576c85bd', 32)
), filters AS (
    SELECT s.searchId, s.query, (
        SELECT json_group_array(chartId) FROM (
            SELECT DISTINCT chartId FROM chartLabel
            WHERE labelId = x.labelId ORDER BY chartId
        )
    ) AS chartIds
    FROM retiredSearches x JOIN search s USING (searchId)
    JOIN _legacy_source_labels l USING (labelId)
    WHERE json_array_length(s.query, '$.chartFilterGroups') = 1
      AND s.query ->> '$.chartFilterGroups[0].resource' = 'LABEL'
      AND s.query ->> '$.chartFilterGroups[0].type' = 'IN_LIST'
      AND s.query ->> '$.chartFilterGroups[0].negate' = 0
      AND json_array_length(s.query, '$.chartFilterGroups[0].labelIds') = 1
      AND s.query ->> '$.chartFilterGroups[0].labelIds[0]' = x.labelId
)
UPDATE search AS s
SET query = json_set(f.query, '$.chartFilterGroups[0]',
                     json_object('resource','CHART_ID','type','IN_LIST','negate',json('false'),
                                 'chartIds',json(f.chartIds)))
FROM filters f WHERE s.searchId = f.searchId AND json_array_length(f.chartIds) > 0;

CREATE TEMP TABLE _chart_label_input AS
SELECT e.* FROM chartLabelVersion e JOIN chartLabel c USING (chartLabelId)
WHERE c.labelId NOT IN (SELECT labelId FROM _legacy_source_labels);
CREATE UNIQUE INDEX _chart_label_input_key ON _chart_label_input (chartLabelId, versionId);

CREATE TEMP TABLE _inf_versions AS
WITH patches(patch, parentPatch, sortOffset) AS (
    VALUES
        ('v1.03', NULL,    -4),
        ('v1.05', 'v1.03', -3),
        ('v1.06', 'v1.05', -2),
        ('v1.07', 'v1.06', -1),
        ('v1.09', 'v1.07',  1)
)
SELECT p.*, v.mixId, v.sortOrder + p.sortOffset AS sortOrder,
       (SELECT max(versionId) FROM version) + row_number() OVER (ORDER BY p.sortOffset) AS versionId
FROM patches p JOIN mix m ON m.internalTitle = 'Infinity'
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'Pre-v1.10';

INSERT INTO version (versionId, mixId, internalTitle, parentVersionId, sortOrder)
SELECT v.versionId, v.mixId, v.patch, p.versionId, v.sortOrder
FROM _inf_versions v LEFT JOIN _inf_versions p ON p.patch = v.parentPatch
ORDER BY v.sortOrder;

WITH RECURSIVE ancestors(versionId, ancestorId, sortOrder, ancestorSortOrder) AS (
    SELECT versionId, versionId, sortOrder, sortOrder FROM _inf_versions
    UNION ALL
    SELECT a.versionId, p.versionId, a.sortOrder, p.sortOrder
    FROM ancestors a JOIN version v ON v.versionId = a.ancestorId
    JOIN version p ON p.versionId = v.parentVersionId
)
INSERT INTO _derived_versionAncestor (versionId, ancestorId, sortOrder, ancestorSortOrder)
SELECT versionId, ancestorId, sortOrder, ancestorSortOrder FROM ancestors;

INSERT INTO _inf_versions
SELECT v.internalTitle, NULL, 0, v.mixId, v.sortOrder, v.versionId
FROM version v JOIN mix m USING (mixId)
WHERE m.internalTitle = 'Infinity' AND v.internalTitle = 'v1.10';

-- The v1.10 changelog lists these charts in the returning rosters of
-- Ignition Starts, D Gang and Summer (Speedy Mix). Use the same IDs on
-- either side of their absence in the earlier Infinity patches.
-- https://archive.org/download/piuinfinityupdates/PiUInf%20Changelogs.txt
CREATE TEMP TABLE _inf_v110_returning_charts (chartId INTEGER PRIMARY KEY);
INSERT INTO _inf_v110_returning_charts
SELECT value FROM json_each('[101,102,103,2485,2486,2489,5014,5015,5016,5017,5018,5020,5023,5169,5170,5171,5172,5173,5174,5175]');

CREATE TEMP TABLE _chart_availability_input AS
SELECT e.chartId, e.versionId, coalesce(o.operationId, e.operationId) AS operationId,
       -- The imported return events use the actual operation, not old PRO credit shorthand.
       CASE WHEN v.versionId IS NOT NULL AND e.chartId IN (5015,5016,5017,5018,5020,5023)
            THEN NULL ELSE e.internalDescription END AS internalDescription
FROM chartVersion e
LEFT JOIN _inf_versions v ON v.versionId = e.versionId AND v.patch = 'v1.10'
LEFT JOIN _inf_v110_returning_charts r ON r.chartId = e.chartId AND v.versionId IS NOT NULL
LEFT JOIN operation o ON o.internalTitle = 'REVIVE' AND r.chartId IS NOT NULL;
CREATE UNIQUE INDEX _chart_availability_input_key ON _chart_availability_input (chartId, versionId);

-- IDs in the following tables are local. Matching requires the same owner
-- and cut. Do not create a song from a removal-only archive entry.
-- The PRO family section below resolves the older chart IDs independently.
-- Andamiro's v1.05 USB manual confirms these Arcade cuts (including the
-- separate LIADZ 2 Another cut). They are present at the modeled entry
-- boundary under catalog continuity: no release note names a later
-- introduction or return for these songs. The manual lists no stock charts.
-- https://piudev.info/manuals/InfinityUSBUsageManualr2.pdf#page=9
CREATE TEMP TABLE _inf_usb_songs (songId INTEGER PRIMARY KEY);
INSERT INTO _inf_usb_songs VALUES
    (4),(5),(8),(12),(13),(17),(21),(22),(23),(25),(26),(28),(29),(30),
    (32),(33),(35),(36),(37),(38),(39),(40),(42),(43),(47),(48),(49),
    (51),(52),(54),(55),(57),(58),(63),(67),(68),(72),(74),(78),(79),
    (81),(82),(83),(85),(86),(91),(92),(93),(94),(96),(97),(98),(100),
    (102),(104),(107),(108),(119),(129),(130),(133),(134),(136),(138),
    (139),(140),(164),(172),(177),(178),(179),(180),(181),(189),(193),
    (195),(196),(361),(397),(408),(427);

-- Remaining v1.09 catalogs without a named song introduction or return.
-- The four PRO remixes already inherit active song entries. The rest
-- use their own later Infinity roster as evidence, not the Arcade cut.
-- https://archive.org/download/piuinfinityupdates/PiUInf%20Changelogs.txt
-- The launch-kit list also explicitly names the six cuts in the second group:
-- https://www.arcadespareparts.com/arcade_boards/music_games/pump_infinity_hdd/13493.html
CREATE TEMP TABLE _inf_initial_cuts (songId INTEGER PRIMARY KEY, inherited INTEGER NOT NULL DEFAULT 0);
INSERT INTO _inf_initial_cuts (songId,inherited) VALUES (53,1),(59,1),(109,1),(110,1);
INSERT INTO _inf_initial_cuts (songId) VALUES
    (594),(595),(598),(613),(615),(616), -- launch-kit Full Songs and Short Cuts
    (44),(60),(88),(89),(99),(116),(120),(141),(143),(144),(145),(146),
    (182),(183),(386),(413),(414),(421),(609), -- other Remixes
    (62),(112),(124),(197),(199),(359),(592),(606), -- other Full Songs
    (147),(148),(149),(150),(151),(152),(153),(154),(155),(156),(157),
    (158),(159),(160),(161),(162),(163),(170),(186),(187),(188),(206); -- other Short Cuts
-- The separately dated v1.10 Full Songs #727/#728 entered Infinity's Arcade
-- catalog with that update; their older World Max history is a different mix.
-- The other unlisted v1.10 additions are alternate versions and hidden
-- unlocks (#715, #720–726); no earlier Infinity roster establishes them.

CREATE TEMP TABLE _inf_song_events(patch TEXT, songId INTEGER, operationTitle TEXT, description TEXT, PRIMARY KEY (patch, songId));
-- The v1.02 Full Song menu shows these seven cuts before the first modeled
-- patch. The corresponding Arcade entries are carried back independently:
-- their later rosters have no documented Infinity debut or return.
-- https://youtu.be/JhYa-8Pgqmo?t=6
INSERT INTO _inf_song_events VALUES
    ('v1.03', 75, 'CROSS', NULL), -- Dignity Full
    ('v1.03', 76, 'CROSS', NULL), -- Dignity Arcade
    ('v1.03', 111, 'CROSS', NULL), -- Love is a Danger Zone 2 Full
    ('v1.03', 50, 'CROSS', NULL), -- Love is a Danger Zone pt. 2 Arcade; inherited
    ('v1.03', 123, 'CROSS', NULL), -- Procedimientos Full
    ('v1.03', 118, 'CROSS', NULL), -- Procedimientos Arcade
    ('v1.03', 367, 'CROSS', NULL), -- Shock Full
    ('v1.03', 366, 'CROSS', NULL), -- Shock Arcade
    ('v1.03', 391, 'CROSS', NULL), -- Wanna Full
    ('v1.03', 390, 'CROSS', NULL), -- Wanna Arcade
    ('v1.03', 401, 'CROSS', NULL), -- Fly Full
    ('v1.03', 400, 'CROSS', NULL), -- Fly Arcade; inherited
    ('v1.03', 410, 'CROSS', NULL), -- La La La Full
    ('v1.03', 409, 'CROSS', NULL), -- La La La Arcade
    ('v1.03', 15, 'DELETE', NULL), -- Ignition Starts: returns in v1.10.
    ('v1.03', 431, 'DELETE', NULL), -- D Gang: returns in v1.10.
    ('v1.03', 704, 'DELETE', NULL), -- Summer (Speedy Mix): returns in v1.10.
    ('v1.03', 16, 'CROSS', NULL),
    ('v1.03', 18, 'CROSS', NULL),
    ('v1.03', 19, 'CROSS', NULL),
    ('v1.03', 20, 'CROSS', NULL),
    ('v1.03', 24, 'CROSS', NULL),
    ('v1.03', 34, 'CROSS', NULL),
    ('v1.03', 41, 'CROSS', NULL),
    ('v1.03', 113, 'CROSS', NULL),
    ('v1.03', 114, 'CROSS', NULL),
    ('v1.03', 115, 'CROSS', NULL),
    ('v1.03', 127, 'CROSS', NULL), -- Dance Vibrations: earlier NX2 appearance and v1.03 charts
    ('v1.03', 128, 'CROSS', 'Song scrolls at regular BPM but the chart looks like it still scrolls at double (on rhythm skin). Use regular speeds just fine.'),
    ('v1.03', 132, 'CROSS', NULL),
    ('v1.03', 137, 'CROSS', NULL), -- Hello William: earlier Fiesta appearance and v1.03 chart
    ('v1.03', 167, 'CROSS', NULL),
    ('v1.03', 173, 'CROSS', NULL),
    ('v1.03', 175, 'CROSS', NULL),
    ('v1.03', 192, 'CROSS', NULL),
    ('v1.03', 209, 'CROSS', NULL),
    -- All eight Arcade cuts already have an INSERT in Fiesta 2 v1.00.
    ('v1.03', 210, 'CROSS', NULL),
    ('v1.03', 211, 'CROSS', NULL),
    ('v1.03', 212, 'CROSS', NULL),
    ('v1.03', 213, 'CROSS', NULL),
    ('v1.03', 214, 'CROSS', NULL),
    ('v1.03', 215, 'CROSS', NULL),
    ('v1.03', 216, 'CROSS', NULL),
    ('v1.03', 217, 'CROSS', NULL),
    ('v1.03', 264, 'CROSS', NULL),
    ('v1.03', 268, 'CROSS', NULL),
    ('v1.03', 275, 'CROSS', NULL),
    ('v1.03', 276, 'CROSS', NULL),
    ('v1.03', 358, 'CROSS', NULL),
    ('v1.03', 363, 'CROSS', NULL),
    ('v1.03', 375, 'CROSS', NULL),
    ('v1.03', 405, 'CROSS', NULL),
    ('v1.03', 424, 'CROSS', NULL), -- We Goin' Fly Remix; inherited
    ('v1.03', 453, 'INSERT', NULL),
    ('v1.03', 486, 'INSERT', NULL),
    ('v1.03', 487, 'INSERT', NULL),
    ('v1.03', 488, 'INSERT', NULL),
    ('v1.03', 489, 'INSERT', NULL),
    ('v1.03', 490, 'INSERT', NULL),
    ('v1.03', 492, 'INSERT', NULL),
    ('v1.03', 493, 'INSERT', NULL),
    ('v1.03', 494, 'INSERT', NULL),
    ('v1.03', 495, 'INSERT', NULL),
    ('v1.03', 496, 'INSERT', NULL),
    ('v1.03', 497, 'INSERT', NULL),
    -- The PRO section below reconciles the entries inherited at this boundary.
    ('v1.03', 539, 'INSERT', NULL),
    ('v1.03', 540, 'INSERT', NULL),
    ('v1.03', 541, 'INSERT', NULL),
    ('v1.03', 542, 'INSERT', NULL),
    ('v1.03', 543, 'INSERT', NULL),
    ('v1.03', 544, 'INSERT', NULL),
    ('v1.03', 545, 'INSERT', NULL),
    ('v1.03', 546, 'INSERT', NULL),
    ('v1.03', 547, 'INSERT', NULL),
    ('v1.03', 548, 'INSERT', NULL),
    ('v1.03', 549, 'INSERT', NULL), -- Move It Groove It: v1.03 charts, no prior local song event
    ('v1.03', 551, 'CROSS', NULL),
    ('v1.03', 552, 'INSERT', NULL),
    ('v1.03', 562, 'CROSS', NULL),
    ('v1.03', 564, 'INSERT', NULL), -- Hell Flame: v1.03 chart, no prior local song event
    ('v1.03', 580, 'INSERT', NULL),
    ('v1.03', 581, 'INSERT', NULL),
    ('v1.03', 582, 'INSERT', NULL),
    ('v1.03', 583, 'INSERT', NULL),
    ('v1.03', 584, 'INSERT', NULL),
    ('v1.03', 585, 'INSERT', NULL),
    ('v1.03', 586, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.03', 588, 'INSERT', NULL),
    ('v1.03', 589, 'INSERT', NULL),
    ('v1.03', 600, 'INSERT', 'Unlock required'),
    ('v1.03', 601, 'INSERT', NULL),
    ('v1.03', 614, 'INSERT', NULL),
    ('v1.03', 619, 'INSERT', NULL),
    ('v1.03', 858, 'DELETE', NULL), -- Existing song introduced in Fiesta EX v1.50
    -- Arcade songs in the v1.05 Infinity Software Service Manual.
    -- https://piudev.info/manuals/InfinitySoftwareServiceManualFullr2.pdf
    ('v1.05', 77, 'CROSS', NULL),
    ('v1.05', 131, 'CROSS', NULL),
    ('v1.05', 203, 'CROSS', NULL),
    ('v1.05', 591, 'INSERT', NULL),
    ('v1.05', 607, 'INSERT', NULL),
    ('v1.05', 608, 'INSERT', NULL),
    -- https://youtu.be/QZ3b1ka9QO0?t=3 and https://youtu.be/9nVS-JhOupM?t=1
    ('v1.05', 610, 'INSERT', NULL), -- Beat the Ghost (Short Cut)
    ('v1.05', 611, 'INSERT', NULL), -- Bullfighter's Song (Short Cut)
    -- Team Infinity v1.06/v1.07 changelog.
    -- https://archive.org/download/piuinfinityupdates/PiUInf%20Changelogs.txt
    ('v1.06', 83, 'CROSS', NULL), -- The R15 #3567 still enters in v1.06.
    ('v1.06', 201, 'CROSS', NULL), -- Gargoyle Arcade by the Full Song release.
    ('v1.06', 596, 'INSERT', NULL), -- Gargoyle (Full Song)
    ('v1.06', 618, 'INSERT', NULL),
    ('v1.07', 173, 'UPDATE', 'Fixed the speed issue on S18; the changelog does not identify a chart ID.'),
    ('v1.07', 488, 'UPDATE', 'Added a BGA.'),
    ('v1.07', 490, 'UPDATE', 'Added a BGA.'),
    ('v1.07', 495, 'UPDATE', 'Corrected the artist credit on the title card.'),
    ('v1.07', 497, 'UPDATE', 'Fixed the BGA loop.'),
    ('v1.07', 581, 'UPDATE', 'Fixed missing charts; the changelog does not list their IDs.'),
    -- Both Full Song cuts are visible in v1.02; v1.03 is the first modeled
    -- snapshot. The later v1.07 additions are charts, not these songs.
    -- https://youtu.be/JhYa-8Pgqmo?t=7 and ?t=22
    ('v1.03', 593, 'INSERT', NULL),
    ('v1.03', 605, 'INSERT', NULL),
    ('v1.09', 4, 'CROSS', NULL),
    ('v1.09', 5, 'CROSS', NULL),
    ('v1.09', 7, 'CROSS', NULL),
    ('v1.09', 8, 'CROSS', NULL),
    ('v1.09', 10, 'CROSS', NULL),
    ('v1.09', 12, 'CROSS', NULL),
    ('v1.09', 13, 'CROSS', NULL),
    ('v1.09', 17, 'CROSS', NULL),
    ('v1.09', 21, 'CROSS', NULL),
    ('v1.09', 22, 'CROSS', NULL),
    ('v1.09', 23, 'REVIVE', NULL), -- Older archive event; the USB catalog places the cut at the boundary.
    ('v1.09', 25, 'CROSS', NULL),
    ('v1.09', 26, 'CROSS', NULL),
    ('v1.09', 28, 'CROSS', NULL),
    ('v1.09', 29, 'CROSS', NULL),
    ('v1.09', 30, 'CROSS', NULL),
    ('v1.09', 32, 'CROSS', NULL),
    ('v1.09', 33, 'CROSS', NULL),
    ('v1.09', 35, 'CROSS', NULL),
    ('v1.09', 36, 'CROSS', NULL),
    ('v1.09', 37, 'CROSS', NULL),
    ('v1.09', 38, 'CROSS', NULL),
    ('v1.09', 39, 'CROSS', NULL),
    ('v1.09', 40, 'CROSS', NULL),
    ('v1.09', 42, 'CROSS', NULL),
    ('v1.09', 43, 'CROSS', NULL),
    ('v1.09', 44, 'CROSS', NULL),
    ('v1.09', 47, 'CROSS', NULL),
    ('v1.09', 48, 'CROSS', NULL),
    ('v1.09', 49, 'CROSS', NULL),
    ('v1.09', 51, 'CROSS', NULL),
    ('v1.09', 52, 'CROSS', NULL),
    ('v1.09', 53, 'CROSS', NULL),
    ('v1.09', 54, 'CROSS', NULL),
    ('v1.09', 55, 'CROSS', NULL),
    ('v1.09', 57, 'CROSS', NULL),
    ('v1.09', 58, 'CROSS', NULL),
    ('v1.09', 59, 'CROSS', NULL),
    ('v1.09', 60, 'CROSS', NULL),
    ('v1.09', 62, 'CROSS', NULL),
    ('v1.09', 63, 'CROSS', NULL),
    ('v1.09', 65, 'CROSS', NULL),
    ('v1.09', 67, 'CROSS', NULL),
    ('v1.09', 68, 'CROSS', NULL),
    ('v1.09', 72, 'CROSS', NULL),
    ('v1.09', 74, 'CROSS', NULL),
    ('v1.09', 77, 'EXISTS', NULL),
    ('v1.09', 78, 'CROSS', NULL),
    ('v1.09', 79, 'CROSS', NULL),
    ('v1.09', 81, 'CROSS', NULL),
    ('v1.09', 82, 'CROSS', NULL),
    ('v1.09', 85, 'CROSS', NULL),
    ('v1.09', 86, 'CROSS', NULL),
    ('v1.09', 88, 'CROSS', NULL),
    ('v1.09', 89, 'CROSS', NULL),
    ('v1.09', 91, 'CROSS', NULL),
    ('v1.09', 92, 'CROSS', NULL),
    ('v1.09', 93, 'CROSS', NULL),
    ('v1.09', 94, 'CROSS', NULL),
    ('v1.09', 96, 'CROSS', NULL),
    ('v1.09', 97, 'CROSS', NULL),
    ('v1.09', 98, 'CROSS', NULL),
    ('v1.09', 99, 'CROSS', NULL),
    ('v1.09', 100, 'CROSS', NULL),
    ('v1.09', 102, 'CROSS', NULL),
    ('v1.09', 104, 'CROSS', NULL),
    ('v1.09', 107, 'CROSS', NULL),
    ('v1.09', 108, 'CROSS', NULL),
    ('v1.09', 109, 'CROSS', NULL),
    ('v1.09', 110, 'CROSS', NULL),
    ('v1.09', 112, 'CROSS', NULL),
    ('v1.09', 116, 'CROSS', NULL),
    ('v1.09', 119, 'CROSS', NULL),
    ('v1.09', 120, 'CROSS', NULL),
    ('v1.09', 124, 'CROSS', NULL),
    ('v1.09', 127, 'EXISTS', NULL),
    ('v1.09', 129, 'CROSS', NULL),
    ('v1.09', 130, 'CROSS', NULL),
    ('v1.09', 131, 'EXISTS', NULL),
    ('v1.09', 133, 'CROSS', NULL),
    ('v1.09', 134, 'CROSS', NULL),
    ('v1.09', 136, 'CROSS', NULL),
    ('v1.09', 137, 'EXISTS', NULL),
    ('v1.09', 138, 'CROSS', NULL),
    ('v1.09', 139, 'CROSS', NULL),
    ('v1.09', 140, 'CROSS', NULL),
    ('v1.09', 141, 'CROSS', NULL),
    ('v1.09', 143, 'CROSS', NULL),
    ('v1.09', 144, 'CROSS', NULL),
    ('v1.09', 145, 'CROSS', NULL),
    ('v1.09', 146, 'CROSS', NULL),
    ('v1.09', 147, 'CROSS', NULL),
    ('v1.09', 148, 'CROSS', NULL),
    ('v1.09', 149, 'CROSS', NULL),
    ('v1.09', 150, 'CROSS', NULL),
    ('v1.09', 151, 'CROSS', NULL),
    ('v1.09', 152, 'CROSS', NULL),
    ('v1.09', 153, 'CROSS', NULL),
    ('v1.09', 154, 'CROSS', NULL),
    ('v1.09', 155, 'CROSS', NULL),
    ('v1.09', 156, 'CROSS', NULL),
    ('v1.09', 157, 'CROSS', NULL),
    ('v1.09', 158, 'CROSS', NULL),
    ('v1.09', 159, 'CROSS', NULL),
    ('v1.09', 160, 'CROSS', NULL),
    ('v1.09', 161, 'CROSS', NULL),
    ('v1.09', 162, 'CROSS', NULL),
    ('v1.09', 163, 'CROSS', NULL),
    ('v1.09', 164, 'CROSS', NULL),
    ('v1.09', 165, 'CROSS', NULL),
    ('v1.09', 170, 'CROSS', NULL),
    ('v1.09', 172, 'CROSS', NULL),
    ('v1.09', 177, 'CROSS', NULL),
    ('v1.09', 178, 'CROSS', NULL),
    ('v1.09', 179, 'CROSS', NULL),
    ('v1.09', 180, 'CROSS', NULL),
    ('v1.09', 181, 'CROSS', NULL),
    ('v1.09', 182, 'CROSS', NULL),
    ('v1.09', 183, 'CROSS', NULL),
    ('v1.09', 184, 'CROSS', NULL),
    ('v1.09', 186, 'CROSS', NULL),
    ('v1.09', 187, 'CROSS', NULL),
    ('v1.09', 188, 'CROSS', NULL),
    ('v1.09', 189, 'CROSS', NULL),
    ('v1.09', 193, 'CROSS', NULL),
    ('v1.09', 195, 'CROSS', NULL),
    ('v1.09', 196, 'CROSS', NULL),
    ('v1.09', 197, 'CROSS', NULL),
    ('v1.09', 199, 'CROSS', NULL),
    ('v1.09', 200, 'CROSS', NULL),
    ('v1.09', 202, 'CROSS', NULL),
    ('v1.09', 203, 'EXISTS', NULL),
    ('v1.09', 204, 'CROSS', NULL),
    ('v1.09', 205, 'CROSS', NULL),
    ('v1.09', 206, 'CROSS', NULL),
    ('v1.09', 207, 'CROSS', NULL),
    ('v1.09', 208, 'CROSS', NULL),
    ('v1.09', 265, 'CROSS', NULL),
    ('v1.09', 266, 'CROSS', NULL),
    ('v1.09', 267, 'CROSS', NULL),
    ('v1.09', 269, 'CROSS', NULL),
    ('v1.09', 270, 'CROSS', NULL),
    ('v1.09', 271, 'CROSS', NULL),
    ('v1.09', 272, 'CROSS', NULL),
    ('v1.09', 273, 'CROSS', NULL),
    ('v1.09', 274, 'CROSS', NULL),
    ('v1.09', 278, 'CROSS', NULL),
    ('v1.09', 279, 'CROSS', NULL),
    ('v1.09', 280, 'CROSS', NULL),
    ('v1.09', 359, 'CROSS', NULL),
    ('v1.09', 361, 'CROSS', NULL),
    ('v1.09', 364, 'CROSS', NULL),
    ('v1.09', 376, 'CROSS', NULL),
    ('v1.09', 386, 'CROSS', NULL),
    ('v1.09', 397, 'CROSS', NULL),
    ('v1.09', 408, 'CROSS', NULL),
    ('v1.09', 413, 'CROSS', NULL),
    ('v1.09', 414, 'CROSS', NULL),
    ('v1.09', 421, 'CROSS', NULL),
    ('v1.09', 427, 'CROSS', NULL),
    ('v1.09', 435, 'CROSS', NULL),
    ('v1.09', 549, 'EXISTS', NULL),
    ('v1.09', 550, 'CROSS', NULL),
    ('v1.09', 553, 'CROSS', NULL),
    ('v1.09', 554, 'CROSS', NULL),
    ('v1.09', 555, 'CROSS', NULL),
    ('v1.09', 556, 'CROSS', NULL),
    ('v1.09', 557, 'CROSS', NULL),
    ('v1.09', 558, 'CROSS', NULL),
    ('v1.09', 559, 'CROSS', NULL),
    ('v1.09', 560, 'CROSS', NULL),
    ('v1.09', 561, 'CROSS', NULL),
    ('v1.09', 563, 'CROSS', NULL),
    ('v1.09', 564, 'EXISTS', NULL),
    ('v1.09', 565, 'CROSS', NULL),
    ('v1.09', 566, 'CROSS', NULL),
    ('v1.09', 567, 'CROSS', NULL),
    ('v1.09', 568, 'CROSS', NULL),
    ('v1.09', 569, 'CROSS', NULL),
    ('v1.09', 570, 'CROSS', NULL),
    ('v1.09', 571, 'CROSS', NULL),
    ('v1.09', 572, 'CROSS', NULL),
    ('v1.09', 573, 'CROSS', NULL),
    ('v1.09', 574, 'CROSS', NULL),
    ('v1.09', 575, 'CROSS', NULL),
    ('v1.09', 576, 'CROSS', NULL),
    ('v1.09', 577, 'CROSS', NULL),
    ('v1.09', 578, 'CROSS', NULL),
    ('v1.09', 579, 'INSERT', NULL),
    ('v1.09', 586, 'EXISTS', 'Available for normal play'),
    ('v1.09', 587, 'INSERT', NULL),
    ('v1.09', 590, 'INSERT', NULL),
    ('v1.09', 592, 'CROSS', NULL),
    ('v1.09', 594, 'INSERT', NULL),
    ('v1.09', 595, 'INSERT', NULL),
    ('v1.09', 597, 'CROSS', NULL),
    ('v1.09', 598, 'CROSS', NULL),
    ('v1.09', 599, 'CROSS', NULL),
    ('v1.09', 600, 'EXISTS', 'Available for normal play'),
    ('v1.09', 602, 'CROSS', NULL),
    ('v1.09', 603, 'CROSS', NULL),
    ('v1.09', 604, 'INSERT', NULL),
    ('v1.09', 606, 'CROSS', NULL),
    ('v1.09', 609, 'CROSS', NULL),
    ('v1.09', 610, 'EXISTS', NULL),
    ('v1.09', 611, 'EXISTS', NULL),
    ('v1.09', 612, 'INSERT', NULL),
    ('v1.09', 613, 'INSERT', NULL),
    ('v1.09', 615, 'INSERT', NULL),
    ('v1.09', 616, 'INSERT', NULL),
    ('v1.09', 617, 'INSERT', NULL);

-- The song and chart indexes are not equally complete. These owners are
-- present in the v1.09 changelog / Chart Select, or have an individual
-- v1.09 chart log that says the chart is available for normal play.
-- https://web.archive.org/web/20190622162252id_/https://piudev.info/infinity-update/?v=3
-- https://youtu.be/DUmMP57QriU?t=60 (Another Truth)
INSERT INTO _inf_song_events VALUES
    ('v1.09',  24, 'EXISTS', NULL),
    ('v1.09', 358, 'EXISTS', NULL),
    ('v1.09', 492, 'EXISTS', NULL),
    ('v1.09', 496, 'EXISTS', NULL),
    ('v1.09', 543, 'EXISTS', NULL),
    ('v1.09', 547, 'EXISTS', NULL),
    ('v1.09', 583, 'EXISTS', NULL),
    ('v1.09', 588, 'EXISTS', NULL),
    ('v1.09', 589, 'EXISTS', NULL),
    -- Additional owners confirmed by the chart-level normal-play notes below.
    ('v1.09', 211, 'EXISTS', NULL),
    ('v1.09', 215, 'EXISTS', NULL),
    ('v1.09', 216, 'EXISTS', NULL),
    ('v1.09', 217, 'EXISTS', NULL),
    ('v1.09', 453, 'EXISTS', NULL),
    ('v1.09', 487, 'EXISTS', NULL),
    ('v1.09', 489, 'EXISTS', NULL),
    ('v1.09', 493, 'EXISTS', NULL),
    ('v1.09', 540, 'EXISTS', NULL),
    ('v1.09', 546, 'EXISTS', NULL),
    ('v1.09', 562, 'EXISTS', NULL),
    ('v1.09', 585, 'EXISTS', NULL);

-- Additional v1.10 owner observations, not song debuts. Do not reactivate
-- all earlier charts of these songs. The other changelog owners inherit.
-- https://web.archive.org/web/20190622162258id_/https://piudev.info/infinity-update/?v=4
-- https://youtu.be/GEkpgQFkJPo?t=1470 (Kill Them! Short Cut)
INSERT INTO _inf_song_events VALUES
    ('v1.10', 15, 'REVIVE', NULL),
    ('v1.10', 431, 'REVIVE', NULL),
    ('v1.10', 704, 'REVIVE', NULL),
    ('v1.10', 210, 'EXISTS', NULL), -- Pop The Track
    ('v1.10', 424, 'EXISTS', NULL), -- We Goin' Fly Remix
    ('v1.10', 539, 'EXISTS', NULL), -- Anubis
    ('v1.10', 544, 'EXISTS', NULL), -- Feels Just Like That Night
    ('v1.10', 541, 'EXISTS', NULL), -- Coming Out, v1.10 Chart Select
    ('v1.10', 548, 'EXISTS', NULL), -- Love Eternal
    ('v1.10', 581, 'EXISTS', NULL), -- Party 4U
    ('v1.10', 618, 'EXISTS', NULL), -- Kill Them! (Short Cut)
    -- The explicitly revived charts, not a documented song revival.
    ('v1.10', 268, 'EXISTS', NULL), -- Ladybug, 3702
    ('v1.10', 542, 'EXISTS', NULL); -- Dawn (Perpetual Mix), 3636

CREATE TEMP TABLE _inf_chart_events(patch TEXT, sourceKey INTEGER, operationTitle TEXT, description TEXT, PRIMARY KEY (patch, sourceKey));
-- The v1.02 menu confirms the Full Song rosters by cut, slot count and
-- mode. Use the later Infinity levels as baselines where the early digits
-- are not legible. Restore the independent Arcade rosters by continuity;
-- keep the documented v1.09 Routine and the separate Music Train slots.
-- https://youtu.be/JhYa-8Pgqmo?t=6
CREATE TEMP TABLE _inf_v103_cut_slots AS
WITH rosters(songId, slots) AS (
    VALUES
      (75,  '[[492,"S","13"],[493,"S","19"],[494,"D","16"],[495,"D","22"]]'), -- Dignity Full
      (76,  '[[496,"D","13"],[497,"D","18"],[498,"D","23"],[499,"S","03"],[500,"S","05"],[501,"S","12"],[502,"S","16"],[503,"S","20"]]'),
      (401, '[[2342,"S","10"],[2343,"S","15"],[2344,"D","17"],[2345,"D","16"]]'), -- Fly Full
      (400, '[[2335,"S","01"],[2336,"S","14"],[2337,"S","06"],[2338,"S","03"],[2339,"D","16"],[2340,"SP","03"],[2341,"DP","04"],[3560,"S","05"]]'),
      (410, '[[2390,"S","14"],[2391,"S","04"],[4259,"DP","04"]]'), -- La La La Full
      (409, '[[2383,"S","05"],[2384,"S","01"],[2385,"S","10"],[2386,"S","03"],[2387,"D","13"],[2388,"SP","02"],[2389,"DP","05"],[3568,"S","05"]]'),
      (111, '[[722,"D","21"],[723,"S","19"],[4260,"DP","20"]]'), -- Love is a Danger Zone 2 Full
      (50,  '[[345,"D","17"],[346,"D","23"],[347,"S","04"],[348,"S","07"],[349,"S","09"],[350,"S","15"],[351,"S","21"]]'),
      (123, '[[771,"S","06"],[772,"S","17"],[773,"D","07"]]'), -- Procedimientos Full
      (118, '[[748,"D","07"],[749,"D","16"],[750,"S","03"],[751,"S","07"],[752,"S","15"]]'),
      (367, '[[2156,"S","17"],[2157,"D","15"]]'), -- Shock Full
      (366, '[[2148,"S","03"],[2149,"S","05"],[2150,"S","08"],[2151,"S","14"],[2152,"S","16"],[2153,"D","04"],[2154,"D","15"],[2155,"DP","05"]]'),
      (391, '[[2290,"S","16"]]'), -- Wanna Full
      (390, '[[2281,"S","09"],[2282,"S","02"],[2283,"S","16"],[2284,"S","04"],[2285,"D","17"],[2286,"D","03"],[2287,"D","12"],[2288,"SP","02"],[2289,"DP","05"]]'),
      (184, '[[1086,"D","15"],[1087,"D","18"]]') -- Two Interference Full Doubles, separate from the known Single
)
SELECT c.chartId AS sourceKey, m.internalTitle AS modeTitle, j.value ->> 2 AS level
FROM rosters x CROSS JOIN json_each(x.slots) j
JOIN chart c ON c.chartId = (j.value ->> 0) AND c.songId = x.songId
JOIN mode m ON m.internalAbbreviation = (j.value ->> 1);

INSERT INTO _inf_chart_events
SELECT 'v1.03', sourceKey, 'CROSS', NULL FROM _inf_v103_cut_slots;

INSERT INTO _inf_chart_events
SELECT 'v1.03', chartId, 'DELETE', NULL FROM _inf_v110_returning_charts;
DROP TABLE _inf_v110_returning_charts;

-- These slots are carried back to the first modeled patch of their cut:
-- later availability with no documented introduction or return.
WITH catalog(patch, operationTitle, ids) AS (
    VALUES
      ('v1.03', 'CROSS', '[115,116,117,118,119,120,121,122,123,124,125,126,127,128,129,130,131,132,133,134,135,3129]'),
      ('v1.03', 'CROSS', '[726,727,728,729,730,731,732,733,828,829,830,831,832,833,834,835,836]'),
      ('v1.03', 'CROSS', '[999,1000,1001,1002,1003,1004,1014,1015,1016,1017,1018,1019,1020,1021,1022,1023,1110,1111,1112,1113]'),
      ('v1.03', 'CROSS', '[2098,2099,2100,2101,2102,2103,2104,2105,2106,2129,2130,2131,2132,2133,2134,2135,2136,2137,2138]'),
      ('v1.03', 'CROSS', '[2205,2206,2207,2208,2209,2210,2211,2212,2213,2214,2361,2362,2363,2364,2365,2366,2367,2446,2447,2448,2449,2450]'),
      ('v1.03', 'INSERT', '[4271,4320,4321,4322,4336,4337,4338]'),
      ('v1.05', 'CROSS', '[819,820,821,822,823,824,825,826,827]')
)
INSERT INTO _inf_chart_events
SELECT patch, j.value, operationTitle, NULL FROM catalog CROSS JOIN json_each(ids) j;

INSERT INTO _inf_chart_events VALUES
    ('v1.03', 734, 'CROSS', NULL),
    ('v1.03', 735, 'CROSS', NULL),
    ('v1.03', 736, 'CROSS', NULL),
    ('v1.03', 737, 'CROSS', NULL),
    ('v1.03', 738, 'CROSS', NULL),
    ('v1.03', 783, 'CROSS', NULL),
    ('v1.03', 784, 'CROSS', NULL),
    ('v1.03', 785, 'CROSS', NULL),
    ('v1.03', 786, 'CROSS', NULL),
    ('v1.03', 787, 'CROSS', NULL),
    ('v1.03', 788, 'CROSS', NULL),
    ('v1.03', 789, 'CROSS', NULL),
    ('v1.03', 790, 'CROSS', NULL),
    ('v1.03', 791, 'CROSS', NULL),
    ('v1.03', 792, 'CROSS', NULL),
    ('v1.03', 793, 'CROSS', NULL),
    ('v1.03', 794, 'CROSS', NULL),
    ('v1.03', 795, 'CROSS', NULL),
    ('v1.03', 796, 'CROSS', NULL),
    ('v1.03', 797, 'CROSS', NULL),
    ('v1.03', 972, 'CROSS', NULL),
    ('v1.03', 973, 'CROSS', NULL),
    -- These chart IDs already have an INSERT in Fiesta 2 v1.00.
    ('v1.03', 1237, 'CROSS', NULL),
    ('v1.03', 1247, 'CROSS', NULL),
    ('v1.03', 1248, 'CROSS', NULL),
    ('v1.03', 1249, 'CROSS', NULL),
    ('v1.03', 1250, 'CROSS', NULL),
    ('v1.03', 1251, 'CROSS', NULL),
    ('v1.03', 1256, 'CROSS', NULL),
    ('v1.03', 1257, 'CROSS', NULL),
    ('v1.03', 1258, 'CROSS', NULL),
    ('v1.03', 1259, 'CROSS', NULL),
    ('v1.03', 1260, 'CROSS', NULL),
    ('v1.03', 1264, 'CROSS', NULL),
    ('v1.03', 1265, 'CROSS', NULL),
    ('v1.03', 1268, 'CROSS', NULL),
    ('v1.03', 1272, 'CROSS', 'Unlock condition: Clear "Remix Train"'),
    ('v1.03', 1273, 'CROSS', NULL),
    ('v1.03', 1274, 'CROSS', NULL),
    ('v1.03', 1276, 'CROSS', 'Unlock condition: Clear "Remix Train"'),
    ('v1.03', 1278, 'CROSS', NULL),
    ('v1.03', 1283, 'CROSS', NULL),
    ('v1.03', 1284, 'CROSS', NULL),
    ('v1.03', 1285, 'CROSS', NULL),
    ('v1.03', 1286, 'CROSS', 'Unlock condition: Clear "Remix Train"'),
    ('v1.03', 1288, 'CROSS', NULL),
    ('v1.03', 1543, 'CROSS', NULL),
    ('v1.03', 1544, 'CROSS', NULL),
    ('v1.03', 1545, 'CROSS', NULL),
    ('v1.03', 1610, 'CROSS', NULL),
    ('v1.03', 1611, 'CROSS', NULL),
    ('v1.03', 1612, 'CROSS', NULL),
    ('v1.03', 2978, 'INSERT', NULL),
    ('v1.03', 2979, 'INSERT', 'Unlock condition: 20 total sessions.'),
    ('v1.03', 2980, 'INSERT', NULL),
    ('v1.03', 2982, 'INSERT', NULL),
    ('v1.03', 2984, 'INSERT', 'Unlock condition: 40 total sessions.'),
    ('v1.03', 2985, 'INSERT', NULL),
    ('v1.03', 2986, 'INSERT', NULL),
    ('v1.03', 2987, 'INSERT', NULL),
    ('v1.03', 2989, 'INSERT', NULL),
    ('v1.03', 2990, 'INSERT', NULL),
    ('v1.03', 2991, 'INSERT', NULL),
    ('v1.03', 2992, 'INSERT', NULL),
    ('v1.03', 2993, 'INSERT', NULL),
    ('v1.03', 2994, 'INSERT', NULL),
    ('v1.03', 2995, 'INSERT', NULL),
    ('v1.03', 2996, 'INSERT', NULL),
    ('v1.03', 2997, 'INSERT', NULL),
    ('v1.03', 2998, 'INSERT', NULL),
    ('v1.03', 3001, 'INSERT', NULL),
    ('v1.03', 3002, 'INSERT', NULL),
    ('v1.03', 3004, 'INSERT', NULL),
    ('v1.03', 3006, 'INSERT', 'Unlock condition: 45 total sessions'),
    ('v1.03', 3007, 'INSERT', NULL),
    ('v1.03', 3008, 'INSERT', NULL),
    ('v1.03', 3009, 'INSERT', NULL),
    ('v1.03', 3010, 'INSERT', NULL),
    ('v1.03', 3011, 'INSERT', NULL),
    ('v1.03', 3013, 'INSERT', NULL),
    ('v1.03', 3014, 'INSERT', NULL),
    ('v1.03', 3015, 'INSERT', NULL),
    ('v1.03', 3016, 'INSERT', NULL),
    ('v1.03', 3017, 'INSERT', 'Unlock condition: 10 total sessions.'),
    ('v1.03', 3018, 'INSERT', NULL),
    ('v1.03', 3019, 'INSERT', NULL),
    ('v1.03', 3020, 'INSERT', NULL),
    ('v1.03', 3021, 'INSERT', NULL),
    ('v1.03', 3022, 'INSERT', NULL),
    ('v1.03', 3023, 'INSERT', NULL),
    ('v1.03', 3024, 'INSERT', NULL),
    ('v1.03', 3025, 'INSERT', NULL),
    ('v1.03', 3027, 'INSERT', NULL),
    ('v1.03', 3028, 'INSERT', NULL),
    ('v1.03', 3029, 'INSERT', NULL),
    ('v1.03', 3030, 'INSERT', NULL),
    ('v1.03', 3031, 'INSERT', NULL),
    ('v1.03', 3032, 'INSERT', NULL),
    ('v1.03', 3033, 'INSERT', NULL),
    ('v1.03', 3034, 'INSERT', NULL),
    ('v1.03', 3035, 'INSERT', NULL),
    ('v1.03', 3037, 'INSERT', NULL),
    ('v1.03', 3038, 'INSERT', NULL),
    ('v1.03', 3039, 'INSERT', 'Unlock condition: 5 total sessions.'),
    ('v1.03', 3040, 'INSERT', NULL),
    ('v1.03', 3041, 'INSERT', NULL),
    ('v1.03', 3043, 'INSERT', NULL),
    ('v1.03', 3044, 'INSERT', NULL),
    ('v1.03', 3045, 'INSERT', NULL),
    ('v1.03', 3049, 'INSERT', NULL),
    ('v1.03', 3051, 'INSERT', NULL),
    ('v1.03', 3052, 'INSERT', NULL),
    ('v1.03', 3053, 'INSERT', NULL),
    ('v1.03', 3054, 'INSERT', 'Unlock condition: 60 total sessions.'),
    ('v1.03', 3056, 'INSERT', NULL),
    ('v1.03', 3057, 'INSERT', NULL),
    ('v1.03', 3059, 'INSERT', NULL),
    ('v1.03', 3060, 'INSERT', NULL),
    ('v1.03', 3061, 'INSERT', NULL),
    ('v1.03', 3062, 'INSERT', NULL),
    ('v1.03', 3063, 'INSERT', NULL),
    ('v1.03', 3064, 'INSERT', NULL),
    ('v1.03', 3065, 'INSERT', 'Part of a Music train. Unlock required.'),
    ('v1.03', 3067, 'INSERT', NULL),
    ('v1.03', 3068, 'INSERT', NULL),
    ('v1.03', 3069, 'INSERT', NULL),
    ('v1.03', 3070, 'INSERT', NULL),
    ('v1.03', 3072, 'INSERT', NULL),
    ('v1.03', 3073, 'INSERT', NULL),
    ('v1.03', 3074, 'INSERT', NULL),
    ('v1.03', 3076, 'INSERT', NULL),
    ('v1.03', 3077, 'INSERT', NULL),
    ('v1.03', 3078, 'INSERT', NULL),
    ('v1.03', 3080, 'INSERT', NULL),
    ('v1.03', 3081, 'INSERT', NULL),
    ('v1.03', 3082, 'INSERT', NULL),
    ('v1.03', 3083, 'INSERT', NULL),
    ('v1.03', 3084, 'INSERT', NULL),
    ('v1.03', 3085, 'INSERT', NULL),
    ('v1.03', 3086, 'INSERT', NULL),
    ('v1.03', 3087, 'INSERT', 'Unlock condition: 15 total sessions.'),
    ('v1.03', 3089, 'INSERT', NULL),
    ('v1.03', 3090, 'INSERT', NULL),
    ('v1.03', 3091, 'INSERT', NULL),
    ('v1.03', 3094, 'INSERT', NULL),
    ('v1.03', 3097, 'INSERT', NULL),
    ('v1.03', 3098, 'INSERT', NULL),
    ('v1.03', 3099, 'INSERT', NULL),
    ('v1.03', 3104, 'INSERT', NULL),
    ('v1.03', 3105, 'INSERT', NULL),
    ('v1.03', 3106, 'INSERT', NULL),
    ('v1.03', 3107, 'INSERT', NULL),
    ('v1.03', 3108, 'INSERT', 'Unlock condition: 80 total sessions.'),
    ('v1.03', 3109, 'INSERT', NULL),
    ('v1.03', 3110, 'INSERT', NULL),
    ('v1.03', 3112, 'INSERT', NULL),
    ('v1.03', 3114, 'INSERT', NULL),
    ('v1.03', 3115, 'INSERT', NULL),
    ('v1.03', 3116, 'INSERT', NULL),
    ('v1.03', 3117, 'INSERT', 'Unlock condition: 25 total sessions.'),
    ('v1.03', 3118, 'INSERT', NULL),
    ('v1.03', 3119, 'INSERT', NULL),
    ('v1.03', 3120, 'INSERT', NULL),
    ('v1.03', 3121, 'INSERT', NULL),
    ('v1.03', 3577, 'INSERT', 'Unlock condition: Pass "PIU Derby #1" in Mission Zone 1'),
    ('v1.03', 3599, 'EXISTS', NULL),
    ('v1.03', 3600, 'EXISTS', NULL),
    ('v1.03', 3601, 'EXISTS', NULL),
    ('v1.03', 3602, 'EXISTS', NULL),
    ('v1.03', 3603, 'EXISTS', NULL),
    ('v1.03', 3604, 'EXISTS', NULL),
    ('v1.03', 3605, 'EXISTS', NULL),
    ('v1.03', 3607, 'EXISTS', NULL),
    ('v1.03', 3608, 'EXISTS', NULL),
    ('v1.03', 3609, 'EXISTS', NULL),
    ('v1.03', 3610, 'EXISTS', NULL),
    ('v1.03', 3611, 'EXISTS', NULL),
    ('v1.03', 3612, 'EXISTS', NULL),
    ('v1.03', 3613, 'EXISTS', NULL),
    ('v1.03', 3614, 'INSERT', 'Unlock condition: 50 total sessions.'),
    ('v1.03', 3615, 'EXISTS', NULL),
    ('v1.03', 3616, 'EXISTS', NULL),
    ('v1.03', 3617, 'EXISTS', NULL),
    ('v1.03', 3618, 'EXISTS', NULL),
    ('v1.03', 3619, 'EXISTS', NULL),
    ('v1.03', 3620, 'EXISTS', NULL),
    ('v1.03', 3621, 'EXISTS', 'Moved from NM to HDB'),
    ('v1.03', 3622, 'DELETE', NULL),
    ('v1.03', 3623, 'EXISTS', NULL),
    ('v1.03', 3624, 'EXISTS', NULL),
    ('v1.03', 3625, 'EXISTS', NULL),
    ('v1.03', 3626, 'EXISTS', NULL),
    ('v1.03', 3627, 'EXISTS', NULL),
    ('v1.03', 3628, 'EXISTS', NULL),
    ('v1.03', 3629, 'EXISTS', NULL),
    ('v1.03', 3630, 'EXISTS', NULL),
    ('v1.03', 3631, 'EXISTS', NULL),
    ('v1.03', 3632, 'EXISTS', NULL),
    ('v1.03', 3633, 'EXISTS', NULL),
    ('v1.03', 3634, 'EXISTS', NULL),
    ('v1.03', 3635, 'EXISTS', 'Moved from FS to HDB'),
    ('v1.03', 3636, 'DELETE', NULL),
    ('v1.03', 3637, 'EXISTS', NULL),
    ('v1.03', 3638, 'EXISTS', NULL),
    ('v1.03', 3639, 'EXISTS', NULL),
    ('v1.03', 3640, 'EXISTS', NULL),
    ('v1.03', 3641, 'EXISTS', NULL),
    ('v1.03', 3642, 'EXISTS', NULL),
    ('v1.03', 3643, 'EXISTS', NULL),
    ('v1.03', 3644, 'EXISTS', NULL),
    ('v1.03', 3645, 'EXISTS', NULL),
    ('v1.03', 3646, 'EXISTS', NULL),
    ('v1.03', 3647, 'EXISTS', NULL),
    ('v1.03', 3648, 'EXISTS', NULL),
    ('v1.03', 3649, 'EXISTS', NULL),
    ('v1.03', 3650, 'EXISTS', NULL),
    ('v1.03', 3653, 'EXISTS', NULL),
    ('v1.03', 3654, 'EXISTS', NULL),
    ('v1.03', 3655, 'EXISTS', NULL),
    ('v1.03', 3656, 'EXISTS', NULL),
    ('v1.03', 3657, 'EXISTS', NULL),
    ('v1.03', 3658, 'EXISTS', NULL),
    ('v1.03', 3659, 'EXISTS', NULL),
    ('v1.03', 3660, 'INSERT', NULL),
    ('v1.03', 3661, 'EXISTS', NULL),
    ('v1.03', 3662, 'EXISTS', NULL),
    ('v1.03', 3663, 'EXISTS', NULL),
    ('v1.03', 3664, 'EXISTS', NULL),
    ('v1.03', 3665, 'EXISTS', NULL),
    ('v1.03', 3666, 'EXISTS', NULL),
    ('v1.03', 3667, 'EXISTS', NULL),
    ('v1.03', 3668, 'INSERT', NULL),
    ('v1.03', 3669, 'EXISTS', NULL),
    ('v1.03', 3670, 'EXISTS', NULL),
    ('v1.03', 3671, 'EXISTS', NULL),
    ('v1.03', 3672, 'REVIVE', NULL),
    ('v1.03', 3673, 'EXISTS', NULL),
    ('v1.03', 3674, 'REVIVE', NULL),
    ('v1.03', 3675, 'EXISTS', NULL),
    ('v1.03', 3676, 'EXISTS', NULL),
    ('v1.03', 3677, 'EXISTS', NULL),
    ('v1.03', 3678, 'EXISTS', NULL),
    ('v1.03', 3679, 'EXISTS', NULL),
    ('v1.03', 3680, 'EXISTS', NULL),
    ('v1.03', 3681, 'EXISTS', NULL),
    ('v1.03', 3682, 'EXISTS', NULL),
    ('v1.03', 3683, 'EXISTS', NULL),
    ('v1.03', 3684, 'EXISTS', NULL),
    ('v1.03', 3685, 'INSERT', 'Unlock condition: Pass "Hnu~ Music" in Zone 3'),
    ('v1.03', 3686, 'EXISTS', NULL),
    ('v1.03', 3687, 'EXISTS', NULL),
    ('v1.03', 3688, 'EXISTS', NULL),
    ('v1.03', 3689, 'EXISTS', NULL),
    ('v1.03', 3690, 'EXISTS', NULL),
    ('v1.03', 3691, 'EXISTS', NULL),
    ('v1.03', 3692, 'EXISTS', NULL),
    ('v1.03', 3693, 'DELETE', NULL),
    ('v1.03', 3695, 'EXISTS', NULL),
    ('v1.03', 3696, 'EXISTS', NULL),
    ('v1.03', 3697, 'EXISTS', NULL),
    ('v1.03', 3698, 'EXISTS', NULL),
    ('v1.03', 3699, 'EXISTS', NULL),
    ('v1.03', 3700, 'EXISTS', NULL),
    ('v1.03', 3701, 'EXISTS', NULL),
    ('v1.03', 3702, 'DELETE', NULL),
    ('v1.03', 3703, 'EXISTS', NULL),
    ('v1.03', 3704, 'EXISTS', NULL),
    ('v1.03', 3705, 'EXISTS', NULL),
    ('v1.03', 3706, 'EXISTS', NULL),
    ('v1.03', 3707, 'EXISTS', NULL),
    ('v1.03', 3708, 'EXISTS', NULL),
    ('v1.03', 3709, 'EXISTS', NULL),
    ('v1.03', 3710, 'EXISTS', NULL),
    ('v1.03', 3711, 'EXISTS', NULL),
    ('v1.03', 3712, 'EXISTS', NULL),
    ('v1.03', 3713, 'EXISTS', NULL),
    ('v1.03', 3714, 'EXISTS', NULL),
    ('v1.03', 3715, 'EXISTS', NULL),
    ('v1.03', 3716, 'EXISTS', NULL),
    ('v1.03', 3717, 'EXISTS', NULL),
    ('v1.03', 3718, 'EXISTS', NULL),
    ('v1.03', 3719, 'EXISTS', NULL),
    ('v1.03', 3720, 'EXISTS', NULL),
    ('v1.03', 3721, 'EXISTS', NULL),
    ('v1.03', 3722, 'EXISTS', NULL),
    ('v1.03', 3723, 'EXISTS', NULL),
    ('v1.03', 3724, 'DELETE', NULL),
    ('v1.03', 3725, 'INSERT', 'Unlock condition: Clear "Encore" train'),
    ('v1.03', 3770, 'EXISTS', NULL),
    ('v1.03', 3772, 'EXISTS', 'Moved from FS to HDB.'),
    ('v1.03', 3788, 'EXISTS', NULL),
    ('v1.03', 3789, 'EXISTS', NULL),
    ('v1.03', 3790, 'EXISTS', NULL),
    ('v1.03', 3791, 'EXISTS', NULL),
    ('v1.03', 3792, 'EXISTS', NULL),
    ('v1.03', 3793, 'EXISTS', NULL),
    ('v1.03', 3794, 'EXISTS', NULL),
    ('v1.03', 3892, 'INSERT', 'Unlock condition: 35 total sessions.'),
    ('v1.03', 3917, 'EXISTS', NULL),
    ('v1.03', 4089, 'INSERT', NULL),
    ('v1.03', 4091, 'INSERT', NULL),
    ('v1.03', 4092, 'INSERT', NULL),
    ('v1.03', 4093, 'INSERT', NULL),
    ('v1.03', 4095, 'INSERT', NULL),
    ('v1.03', 4105, 'INSERT', NULL),
    ('v1.03', 4106, 'INSERT', NULL),
    ('v1.03', 4107, 'INSERT', NULL),
    ('v1.03', 4108, 'INSERT', NULL),
    ('v1.03', 4109, 'INSERT', NULL),
    ('v1.03', 4110, 'INSERT', NULL),
    ('v1.03', 4111, 'INSERT', NULL),
    ('v1.03', 4112, 'INSERT', NULL),
    ('v1.03', 4113, 'INSERT', NULL),
    ('v1.03', 4114, 'INSERT', NULL),
    ('v1.03', 4115, 'INSERT', NULL),
    ('v1.03', 4116, 'INSERT', NULL),
    ('v1.03', 4117, 'INSERT', NULL),
    ('v1.03', 4118, 'INSERT', NULL),
    ('v1.03', 4119, 'INSERT', NULL),
    ('v1.03', 4120, 'INSERT', NULL),
    ('v1.03', 4121, 'INSERT', NULL),
    ('v1.03', 4122, 'INSERT', NULL),
    ('v1.03', 4123, 'INSERT', 'Was much harder and rated 23 in beta version. Nerfed down for the final release.'),
    ('v1.03', 4126, 'INSERT', NULL),
    ('v1.03', 4128, 'INSERT', NULL),
    ('v1.03', 4130, 'INSERT', NULL),
    ('v1.03', 4132, 'INSERT', NULL),
    ('v1.03', 4133, 'INSERT', NULL),
    ('v1.03', 4134, 'INSERT', NULL),
    ('v1.03', 4135, 'INSERT', NULL),
    -- Pop The Track Arcade: the v1.10 menu's unmarked S7, S16, D9 and D18
    -- match the Fiesta 2 v1.00 patterns. Carry them back by continuity.
    -- https://youtu.be/GEkpgQFkJPo?t=1016
    ('v1.03', 1224, 'CROSS', NULL),
    ('v1.03', 1226, 'CROSS', NULL),
    ('v1.03', 1228, 'CROSS', NULL),
    ('v1.03', 1229, 'CROSS', NULL),
    ('v1.03', 4136, 'INSERT', NULL),
    ('v1.03', 4137, 'INSERT', NULL),
    ('v1.03', 4138, 'INSERT', NULL),
    ('v1.03', 4139, 'INSERT', NULL),
    ('v1.03', 4140, 'INSERT', NULL),
    ('v1.03', 4141, 'INSERT', NULL),
    ('v1.03', 4142, 'INSERT', NULL),
    ('v1.03', 4143, 'INSERT', NULL),
    ('v1.03', 4144, 'INSERT', NULL),
    ('v1.03', 4145, 'INSERT', NULL),
    ('v1.03', 4146, 'INSERT', NULL),
    ('v1.03', 4147, 'INSERT', NULL),
    ('v1.03', 4148, 'INSERT', NULL),
    ('v1.03', 4149, 'INSERT', NULL),
    ('v1.03', 4150, 'INSERT', NULL),
    ('v1.03', 4151, 'INSERT', NULL),
    ('v1.03', 4152, 'INSERT', NULL),
    ('v1.03', 4153, 'INSERT', 'Unlock condition: Clear "Remix Train"'),
    ('v1.03', 4154, 'INSERT', NULL),
    ('v1.03', 4156, 'INSERT', NULL),
    ('v1.03', 4157, 'INSERT', NULL),
    ('v1.03', 4158, 'INSERT', NULL),
    ('v1.03', 4159, 'INSERT', NULL),
    ('v1.03', 4160, 'INSERT', NULL),
    ('v1.03', 4161, 'INSERT', NULL),
    ('v1.03', 4162, 'INSERT', NULL),
    ('v1.03', 4163, 'INSERT', NULL),
    ('v1.03', 4164, 'INSERT', NULL),
    ('v1.03', 4165, 'INSERT', NULL),
    ('v1.03', 4166, 'INSERT', NULL),
    ('v1.03', 4167, 'INSERT', NULL),
    ('v1.03', 4168, 'INSERT', NULL),
    ('v1.03', 4170, 'INSERT', NULL),
    ('v1.03', 4172, 'INSERT', 'Unlock condition: 70 total sessions.'),
    ('v1.03', 4173, 'INSERT', NULL),
    ('v1.03', 4174, 'INSERT', NULL),
    ('v1.03', 4175, 'INSERT', NULL),
    ('v1.03', 4176, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.03', 4178, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.03', 4179, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.03', 4182, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.03', 4183, 'INSERT', NULL),
    ('v1.03', 4184, 'INSERT', NULL),
    ('v1.03', 4185, 'INSERT', NULL),
    ('v1.03', 4186, 'INSERT', NULL),
    ('v1.03', 4187, 'INSERT', NULL),
    ('v1.03', 4188, 'INSERT', 'Unlock condition: Clear "Doom''s Fear Fall" train'),
    ('v1.03', 4189, 'INSERT', NULL),
    ('v1.03', 4190, 'INSERT', NULL),
    ('v1.03', 4191, 'INSERT', NULL),
    ('v1.03', 4192, 'INSERT', NULL),
    ('v1.03', 4193, 'INSERT', NULL),
    ('v1.03', 4194, 'INSERT', NULL),
    ('v1.03', 4195, 'INSERT', 'Unlock condition: 90 total sessions'),
    ('v1.03', 4207, 'INSERT', NULL),
    ('v1.03', 4208, 'INSERT', NULL),
    ('v1.03', 4209, 'INSERT', NULL),
    ('v1.03', 4210, 'INSERT', NULL),
    ('v1.03', 4211, 'INSERT', NULL),
    ('v1.03', 4212, 'INSERT', NULL),
    ('v1.03', 4213, 'INSERT', NULL),
    ('v1.03', 4214, 'INSERT', NULL),
    ('v1.03', 4215, 'INSERT', NULL),
    ('v1.03', 4218, 'INSERT', NULL),
    ('v1.03', 4219, 'INSERT', NULL),
    ('v1.03', 4220, 'INSERT', NULL),
    ('v1.03', 4221, 'INSERT', NULL),
    ('v1.03', 4222, 'INSERT', NULL),
    ('v1.03', 4223, 'INSERT', NULL),
    ('v1.03', 4225, 'INSERT', NULL),
    ('v1.03', 4226, 'INSERT', NULL),
    ('v1.03', 4227, 'INSERT', NULL),
    ('v1.03', 4268, 'INSERT', 'Unlock required'),
    ('v1.05', 2981, 'INSERT', NULL), -- First modeled appearance; legacy v1.05 records Exists.
    ('v1.05', 3075, 'INSERT', NULL),
    ('v1.05', 3143, 'INSERT', NULL),
    ('v1.05', 3226, 'INSERT', NULL),
    ('v1.05', 3530, 'INSERT', NULL),
    ('v1.05', 3535, 'INSERT', NULL),
    ('v1.05', 3536, 'INSERT', NULL),
    ('v1.05', 3538, 'INSERT', NULL),
    ('v1.05', 3574, 'INSERT', NULL),
    ('v1.05', 3590, 'INSERT', NULL),
    ('v1.05', 3597, 'INSERT', NULL),
    ('v1.05', 3795, 'INSERT', NULL),
    ('v1.05', 3972, 'INSERT', NULL),
    ('v1.05', 4170, 'UPDATE', 'Changes implemented to replace beta version with final version.'),
    ('v1.05', 4171, 'INSERT', NULL),
    ('v1.05', 4177, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.05', 4180, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.05', 4181, 'INSERT', 'Unlock condition: 100 total sessions.'),
    ('v1.05', 4229, 'INSERT', NULL),
    ('v1.05', 4230, 'INSERT', NULL),
    ('v1.05', 4242, 'INSERT', NULL),
    ('v1.05', 4287, 'INSERT', NULL),
    ('v1.05', 4288, 'INSERT', NULL),
    ('v1.05', 4289, 'INSERT', NULL),
    ('v1.05', 4290, 'INSERT', NULL),
    ('v1.05', 4291, 'INSERT', NULL),
    ('v1.05', 4292, 'INSERT', NULL),
    ('v1.05', 4293, 'INSERT', NULL),
    ('v1.05', 4294, 'INSERT', NULL),
    -- Blowin' It Up: early footage matches all four note counters.
    -- https://youtu.be/PGhZ6mCtjB8?t=4, https://youtu.be/ZBro8xHD74Y?t=2, https://youtu.be/VUkTFiBN4v0?t=1
    ('v1.05', 4297, 'INSERT', NULL),
    ('v1.05', 4298, 'INSERT', NULL),
    ('v1.05', 4299, 'INSERT', NULL),
    -- Early footage matches these seven patterns by authors and note counts.
    -- https://youtu.be/__qgZvPwdN4?t=2
    -- https://youtu.be/QZ3b1ka9QO0?t=3 and https://youtu.be/9nVS-JhOupM?t=1
    ('v1.05', 4233, 'INSERT', NULL),
    ('v1.05', 4234, 'INSERT', NULL),
    ('v1.05', 4235, 'INSERT', NULL),
    ('v1.05', 4307, 'INSERT', NULL),
    ('v1.05', 4308, 'INSERT', NULL),
    ('v1.05', 4313, 'INSERT', NULL),
    ('v1.05', 4314, 'INSERT', NULL),
    -- Pop The Track S19/D20 had documented Fiesta 2 debuts in Jan/Sep
    -- 2014. v1.06 (Oct 2014) is the first modeled Infinity patch after
    -- both; continuity from the v1.10 menu, not a dated Infinity debut.
    ('v1.06', 1227, 'CROSS', NULL),
    ('v1.06', 1230, 'CROSS', NULL),
    ('v1.06', 1278, 'UPDATE', 'Team Infinity fixed the Half Double chart in v1.06.'),
    ('v1.06', 2973, 'INSERT', NULL),
    ('v1.06', 2999, 'INSERT', NULL),
    ('v1.06', 3000, 'INSERT', NULL), -- Creatures ov Deception R15, dated by V. Kim: https://youtu.be/rFPn9807JpM?t=4
    ('v1.06', 3079, 'INSERT', NULL),
    ('v1.06', 3088, 'INSERT', NULL), -- Fresh R15, Oct 2014 arcade footage: https://youtu.be/mVbE-mGYj_A?t=24
    ('v1.06', 3193, 'INSERT', NULL), -- Csikos Post R14: https://youtu.be/RbjKTUq-M34?t=130
    ('v1.06', 3564, 'INSERT', NULL),
    ('v1.06', 3567, 'INSERT', NULL), -- K.O.A. R15: prefer the author (https://youtu.be/yXnavdnTVRM?t=4) to Pump Out v1.09.
    ('v1.06', 3575, 'INSERT', NULL), -- Destination R16, Oct 2014 arcade footage: https://youtu.be/RcCiDU5DtSw?t=42
    ('v1.06', 3580, 'INSERT', NULL),
    ('v1.06', 3606, 'INSERT', NULL), -- Pump Out dates this R13 to v1.06; VKIM cites v1.05.
    ('v1.06', 4124, 'INSERT', NULL),
    ('v1.06', 4196, 'INSERT', NULL),
    ('v1.06', 4216, 'INSERT', NULL),
    -- Gargoyle Full S23: https://youtu.be/auZnBswrcVc?t=18
    ('v1.06', 4255, 'INSERT', NULL),
    ('v1.06', 4334, 'INSERT', NULL),
    ('v1.07', 3126, 'INSERT', NULL),
    ('v1.07', 3159, 'INSERT', NULL),
    ('v1.07', 3537, 'INSERT', NULL),
    ('v1.07', 3576, 'INSERT', NULL),
    ('v1.07', 3588, 'INSERT', NULL),
    ('v1.07', 3591, 'INSERT', NULL),
    ('v1.07', 3594, 'INSERT', NULL),
    ('v1.07', 3748, 'INSERT', NULL),
    ('v1.07', 4088, 'INSERT', NULL),
    ('v1.07', 4236, 'INSERT', NULL),
    -- Don't Bother Me Full and We Are Full: https://youtu.be/qrLXZBnb2eg?t=4,
    -- https://youtu.be/iOGFqs33qKY?t=4, https://youtu.be/3cygpRivZY8?t=6, https://youtu.be/bqSaiknrtXQ?t=3
    ('v1.07', 4245, 'INSERT', NULL),
    ('v1.07', 4272, 'INSERT', NULL),
    ('v1.07', 4278, 'INSERT', NULL),
    ('v1.07', 4280, 'INSERT', NULL),
    ('v1.07', 4281, 'INSERT', NULL),
    ('v1.07', 4335, 'INSERT', NULL),
    ('v1.09', 17, 'CROSS', NULL),
    ('v1.09', 18, 'CROSS', NULL),
    ('v1.09', 19, 'CROSS', NULL),
    ('v1.09', 20, 'CROSS', NULL),
    ('v1.09', 21, 'CROSS', NULL),
    ('v1.09', 22, 'CROSS', NULL),
    ('v1.09', 23, 'CROSS', NULL),
    ('v1.09', 24, 'CROSS', NULL),
    ('v1.09', 25, 'CROSS', NULL),
    ('v1.09', 26, 'CROSS', NULL),
    ('v1.09', 27, 'CROSS', NULL),
    ('v1.09', 28, 'CROSS', NULL),
    ('v1.09', 29, 'CROSS', NULL),
    ('v1.09', 30, 'CROSS', NULL),
    ('v1.09', 31, 'CROSS', NULL),
    ('v1.09', 32, 'CROSS', NULL),
    ('v1.09', 33, 'CROSS', NULL),
    ('v1.09', 34, 'CROSS', NULL),
    ('v1.09', 35, 'CROSS', NULL),
    ('v1.09', 36, 'CROSS', NULL),
    ('v1.09', 37, 'CROSS', NULL),
    ('v1.09', 44, 'CROSS', NULL),
    ('v1.09', 45, 'CROSS', NULL),
    ('v1.09', 46, 'CROSS', NULL),
    ('v1.09', 47, 'CROSS', NULL),
    ('v1.09', 48, 'CROSS', NULL),
    ('v1.09', 49, 'CROSS', NULL),
    ('v1.09', 50, 'CROSS', NULL),
    ('v1.09', 51, 'CROSS', NULL),
    ('v1.09', 52, 'CROSS', NULL),
    ('v1.09', 53, 'CROSS', NULL),
    ('v1.09', 54, 'CROSS', NULL),
    ('v1.09', 55, 'CROSS', NULL),
    ('v1.09', 56, 'CROSS', NULL),
    ('v1.09', 57, 'CROSS', NULL),
    ('v1.09', 58, 'CROSS', NULL),
    ('v1.09', 59, 'CROSS', NULL),
    ('v1.09', 60, 'CROSS', NULL),
    ('v1.09', 61, 'CROSS', NULL),
    ('v1.09', 70, 'CROSS', NULL),
    ('v1.09', 71, 'CROSS', NULL),
    ('v1.09', 72, 'CROSS', NULL),
    ('v1.09', 73, 'CROSS', NULL),
    ('v1.09', 74, 'CROSS', NULL),
    ('v1.09', 75, 'CROSS', NULL),
    ('v1.09', 80, 'CROSS', NULL),
    ('v1.09', 81, 'CROSS', NULL),
    ('v1.09', 82, 'CROSS', NULL),
    ('v1.09', 83, 'CROSS', NULL),
    ('v1.09', 84, 'CROSS', NULL),
    ('v1.09', 85, 'CROSS', NULL),
    ('v1.09', 86, 'CROSS', NULL),
    ('v1.09', 87, 'CROSS', NULL),
    ('v1.09', 88, 'CROSS', NULL),
    ('v1.09', 89, 'CROSS', NULL),
    ('v1.09', 90, 'CROSS', NULL),
    ('v1.09', 91, 'CROSS', NULL),
    ('v1.09', 92, 'CROSS', NULL),
    ('v1.09', 93, 'CROSS', NULL),
    ('v1.09', 94, 'CROSS', NULL),
    ('v1.09', 95, 'CROSS', NULL),
    ('v1.09', 96, 'CROSS', NULL),
    ('v1.09', 97, 'CROSS', NULL),
    ('v1.09', 104, 'CROSS', NULL),
    ('v1.09', 105, 'CROSS', NULL),
    ('v1.09', 106, 'CROSS', NULL),
    ('v1.09', 107, 'CROSS', NULL),
    ('v1.09', 108, 'CROSS', NULL),
    ('v1.09', 109, 'CROSS', NULL),
    ('v1.09', 110, 'CROSS', NULL),
    ('v1.09', 111, 'CROSS', NULL),
    ('v1.09', 112, 'CROSS', NULL),
    ('v1.09', 113, 'CROSS', NULL),
    ('v1.09', 114, 'CROSS', NULL),
    ('v1.09', 136, 'CROSS', NULL),
    ('v1.09', 137, 'CROSS', NULL),
    ('v1.09', 138, 'CROSS', NULL),
    ('v1.09', 139, 'CROSS', NULL),
    ('v1.09', 140, 'CROSS', NULL),
    ('v1.09', 141, 'CROSS', NULL),
    ('v1.09', 142, 'CROSS', NULL),
    ('v1.09', 143, 'CROSS', NULL),
    ('v1.09', 144, 'CROSS', NULL),
    ('v1.09', 145, 'CROSS', NULL),
    ('v1.09', 146, 'CROSS', NULL),
    ('v1.09', 147, 'CROSS', NULL),
    ('v1.09', 148, 'CROSS', NULL),
    ('v1.09', 149, 'REVIVE', NULL),
    ('v1.09', 150, 'CROSS', NULL),
    ('v1.09', 151, 'CROSS', NULL),
    ('v1.09', 152, 'REVIVE', NULL),
    ('v1.09', 153, 'CROSS', NULL),
    ('v1.09', 154, 'CROSS', NULL),
    ('v1.09', 155, 'CROSS', NULL),
    ('v1.09', 156, 'CROSS', NULL),
    ('v1.09', 157, 'CROSS', NULL),
    ('v1.09', 158, 'CROSS', NULL),
    ('v1.09', 159, 'CROSS', NULL),
    ('v1.09', 160, 'CROSS', NULL),
    ('v1.09', 161, 'CROSS', NULL),
    ('v1.09', 162, 'CROSS', NULL),
    ('v1.09', 163, 'CROSS', NULL),
    ('v1.09', 164, 'CROSS', NULL),
    ('v1.09', 165, 'CROSS', NULL),
    ('v1.09', 166, 'CROSS', NULL),
    ('v1.09', 167, 'CROSS', NULL),
    ('v1.09', 168, 'CROSS', NULL),
    ('v1.09', 169, 'CROSS', NULL),
    ('v1.09', 170, 'CROSS', NULL),
    ('v1.09', 171, 'CROSS', NULL),
    ('v1.09', 172, 'CROSS', NULL),
    ('v1.09', 173, 'CROSS', NULL),
    ('v1.09', 174, 'CROSS', NULL),
    ('v1.09', 175, 'CROSS', NULL),
    ('v1.09', 176, 'CROSS', NULL),
    ('v1.09', 177, 'CROSS', NULL),
    ('v1.09', 178, 'CROSS', NULL),
    ('v1.09', 188, 'CROSS', NULL),
    ('v1.09', 189, 'CROSS', NULL),
    ('v1.09', 190, 'CROSS', NULL),
    ('v1.09', 191, 'CROSS', NULL),
    ('v1.09', 192, 'CROSS', NULL),
    ('v1.09', 193, 'CROSS', NULL),
    ('v1.09', 194, 'CROSS', NULL),
    ('v1.09', 195, 'CROSS', NULL),
    ('v1.09', 196, 'CROSS', NULL),
    ('v1.09', 197, 'CROSS', NULL),
    ('v1.09', 198, 'CROSS', NULL),
    ('v1.09', 199, 'CROSS', NULL),
    ('v1.09', 200, 'CROSS', NULL),
    ('v1.09', 201, 'CROSS', NULL),
    ('v1.09', 202, 'CROSS', NULL),
    ('v1.09', 203, 'CROSS', NULL),
    ('v1.09', 204, 'CROSS', NULL),
    ('v1.09', 205, 'CROSS', NULL),
    ('v1.09', 206, 'CROSS', NULL),
    ('v1.09', 207, 'CROSS', NULL),
    ('v1.09', 208, 'CROSS', NULL),
    ('v1.09', 209, 'CROSS', NULL),
    ('v1.09', 210, 'CROSS', NULL),
    ('v1.09', 211, 'CROSS', NULL),
    ('v1.09', 216, 'CROSS', NULL),
    ('v1.09', 217, 'CROSS', NULL),
    ('v1.09', 218, 'CROSS', NULL),
    ('v1.09', 219, 'CROSS', NULL),
    ('v1.09', 220, 'CROSS', NULL),
    ('v1.09', 221, 'CROSS', NULL),
    ('v1.09', 222, 'CROSS', NULL),
    ('v1.09', 223, 'CROSS', NULL),
    ('v1.09', 224, 'CROSS', NULL),
    ('v1.09', 225, 'CROSS', NULL),
    ('v1.09', 226, 'CROSS', NULL),
    ('v1.09', 227, 'CROSS', NULL),
    ('v1.09', 228, 'CROSS', NULL),
    ('v1.09', 229, 'CROSS', NULL),
    ('v1.09', 230, 'CROSS', NULL),
    ('v1.09', 231, 'CROSS', NULL),
    ('v1.09', 232, 'CROSS', NULL),
    ('v1.09', 233, 'CROSS', NULL),
    ('v1.09', 234, 'CROSS', NULL),
    ('v1.09', 235, 'CROSS', 'The same pattern is also available separately as HDB10.'),
    ('v1.09', 236, 'CROSS', NULL),
    ('v1.09', 237, 'CROSS', NULL),
    ('v1.09', 238, 'CROSS', NULL),
    ('v1.09', 239, 'CROSS', NULL),
    ('v1.09', 240, 'CROSS', NULL),
    ('v1.09', 241, 'CROSS', NULL),
    ('v1.09', 242, 'CROSS', NULL),
    ('v1.09', 243, 'CROSS', NULL),
    ('v1.09', 244, 'CROSS', NULL),
    ('v1.09', 245, 'CROSS', NULL),
    ('v1.09', 246, 'CROSS', NULL),
    ('v1.09', 247, 'CROSS', NULL),
    ('v1.09', 248, 'CROSS', NULL),
    ('v1.09', 249, 'CROSS', NULL),
    ('v1.09', 250, 'CROSS', NULL),
    ('v1.09', 251, 'CROSS', NULL),
    ('v1.09', 252, 'CROSS', NULL),
    ('v1.09', 253, 'CROSS', NULL),
    ('v1.09', 254, 'CROSS', NULL),
    ('v1.09', 255, 'CROSS', NULL),
    ('v1.09', 256, 'CROSS', NULL),
    ('v1.09', 257, 'CROSS', NULL),
    ('v1.09', 258, 'CROSS', NULL),
    ('v1.09', 259, 'CROSS', NULL),
    ('v1.09', 260, 'CROSS', NULL),
    ('v1.09', 261, 'CROSS', NULL),
    ('v1.09', 262, 'CROSS', NULL),
    ('v1.09', 263, 'CROSS', NULL),
    ('v1.09', 264, 'CROSS', NULL),
    ('v1.09', 265, 'CROSS', NULL),
    ('v1.09', 266, 'CROSS', NULL),
    ('v1.09', 267, 'CROSS', NULL),
    ('v1.09', 268, 'CROSS', NULL),
    ('v1.09', 269, 'CROSS', NULL),
    ('v1.09', 270, 'CROSS', NULL),
    ('v1.09', 271, 'CROSS', NULL),
    ('v1.09', 272, 'CROSS', NULL),
    ('v1.09', 273, 'CROSS', NULL),
    ('v1.09', 274, 'CROSS', NULL),
    ('v1.09', 275, 'CROSS', NULL),
    ('v1.09', 276, 'CROSS', NULL),
    ('v1.09', 277, 'CROSS', NULL),
    ('v1.09', 278, 'CROSS', NULL),
    ('v1.09', 279, 'CROSS', NULL),
    ('v1.09', 280, 'CROSS', NULL),
    ('v1.09', 281, 'CROSS', NULL),
    ('v1.09', 282, 'CROSS', NULL),
    ('v1.09', 283, 'CROSS', NULL),
    ('v1.09', 284, 'CROSS', NULL),
    ('v1.09', 285, 'CROSS', NULL),
    ('v1.09', 286, 'CROSS', NULL),
    ('v1.09', 287, 'CROSS', NULL),
    ('v1.09', 288, 'CROSS', NULL),
    ('v1.09', 289, 'CROSS', NULL),
    ('v1.09', 290, 'CROSS', NULL),
    ('v1.09', 291, 'CROSS', NULL),
    ('v1.09', 293, 'CROSS', NULL),
    ('v1.09', 294, 'CROSS', NULL),
    ('v1.09', 295, 'CROSS', NULL),
    ('v1.09', 296, 'CROSS', NULL),
    ('v1.09', 297, 'CROSS', NULL),
    ('v1.09', 298, 'CROSS', NULL),
    ('v1.09', 299, 'CROSS', NULL),
    ('v1.09', 300, 'CROSS', NULL),
    ('v1.09', 301, 'CROSS', NULL),
    ('v1.09', 302, 'CROSS', NULL),
    ('v1.09', 303, 'CROSS', NULL),
    ('v1.09', 304, 'CROSS', NULL),
    ('v1.09', 305, 'CROSS', NULL),
    ('v1.09', 306, 'CROSS', NULL),
    ('v1.09', 307, 'CROSS', NULL),
    ('v1.09', 321, 'CROSS', NULL),
    ('v1.09', 322, 'CROSS', NULL),
    ('v1.09', 323, 'CROSS', NULL),
    ('v1.09', 324, 'CROSS', NULL),
    ('v1.09', 325, 'CROSS', NULL),
    ('v1.09', 326, 'CROSS', NULL),
    ('v1.09', 327, 'CROSS', NULL),
    ('v1.09', 328, 'CROSS', NULL),
    ('v1.09', 329, 'CROSS', NULL),
    ('v1.09', 330, 'CROSS', NULL),
    ('v1.09', 331, 'CROSS', NULL),
    ('v1.09', 332, 'CROSS', NULL),
    ('v1.09', 333, 'CROSS', NULL),
    ('v1.09', 334, 'CROSS', NULL),
    ('v1.09', 335, 'CROSS', NULL),
    ('v1.09', 336, 'CROSS', NULL),
    ('v1.09', 337, 'CROSS', NULL),
    ('v1.09', 338, 'CROSS', NULL),
    ('v1.09', 339, 'CROSS', NULL),
    ('v1.09', 340, 'CROSS', NULL),
    ('v1.09', 341, 'CROSS', NULL),
    ('v1.09', 342, 'CROSS', NULL),
    ('v1.09', 343, 'CROSS', NULL),
    ('v1.09', 344, 'CROSS', NULL),
    ('v1.09', 352, 'CROSS', NULL),
    ('v1.09', 353, 'CROSS', NULL),
    ('v1.09', 354, 'CROSS', NULL),
    ('v1.09', 355, 'CROSS', NULL),
    ('v1.09', 356, 'CROSS', NULL),
    ('v1.09', 357, 'CROSS', NULL),
    ('v1.09', 358, 'CROSS', NULL),
    ('v1.09', 359, 'CROSS', NULL),
    ('v1.09', 360, 'CROSS', NULL),
    ('v1.09', 361, 'CROSS', NULL),
    ('v1.09', 362, 'CROSS', NULL),
    ('v1.09', 363, 'CROSS', NULL),
    ('v1.09', 364, 'CROSS', NULL),
    ('v1.09', 365, 'CROSS', NULL),
    ('v1.09', 366, 'CROSS', NULL),
    ('v1.09', 367, 'CROSS', NULL),
    ('v1.09', 368, 'CROSS', NULL),
    ('v1.09', 369, 'CROSS', NULL),
    ('v1.09', 370, 'CROSS', NULL),
    ('v1.09', 371, 'CROSS', NULL),
    ('v1.09', 372, 'CROSS', NULL),
    ('v1.09', 373, 'CROSS', NULL),
    ('v1.09', 374, 'CROSS', NULL),
    ('v1.09', 375, 'CROSS', NULL),
    ('v1.09', 376, 'CROSS', NULL),
    ('v1.09', 377, 'CROSS', NULL),
    ('v1.09', 378, 'CROSS', NULL),
    ('v1.09', 379, 'CROSS', NULL),
    ('v1.09', 380, 'CROSS', NULL),
    ('v1.09', 389, 'CROSS', NULL),
    ('v1.09', 390, 'CROSS', NULL),
    ('v1.09', 391, 'CROSS', NULL),
    ('v1.09', 392, 'CROSS', NULL),
    ('v1.09', 393, 'CROSS', NULL),
    ('v1.09', 394, 'CROSS', NULL),
    ('v1.09', 395, 'CROSS', NULL),
    ('v1.09', 396, 'CROSS', NULL),
    ('v1.09', 397, 'CROSS', NULL),
    ('v1.09', 398, 'CROSS', NULL),
    ('v1.09', 399, 'CROSS', NULL),
    ('v1.09', 400, 'CROSS', NULL),
    ('v1.09', 401, 'CROSS', NULL),
    ('v1.09', 402, 'CROSS', NULL),
    ('v1.09', 403, 'CROSS', NULL),
    ('v1.09', 404, 'CROSS', NULL),
    ('v1.09', 405, 'CROSS', NULL),
    ('v1.09', 406, 'CROSS', NULL),
    ('v1.09', 407, 'CROSS', NULL),
    ('v1.09', 408, 'CROSS', NULL),
    ('v1.09', 409, 'CROSS', NULL),
    ('v1.09', 410, 'CROSS', NULL),
    ('v1.09', 414, 'CROSS', NULL),
    ('v1.09', 415, 'CROSS', NULL),
    ('v1.09', 416, 'CROSS', NULL),
    ('v1.09', 417, 'CROSS', NULL),
    ('v1.09', 418, 'CROSS', NULL),
    ('v1.09', 419, 'CROSS', NULL),
    ('v1.09', 420, 'CROSS', NULL),
    ('v1.09', 421, 'CROSS', NULL),
    ('v1.09', 422, 'CROSS', NULL),
    ('v1.09', 423, 'CROSS', NULL),
    ('v1.09', 424, 'CROSS', NULL),
    ('v1.09', 425, 'CROSS', NULL),
    ('v1.09', 432, 'CROSS', NULL),
    ('v1.09', 433, 'CROSS', NULL),
    ('v1.09', 434, 'CROSS', NULL),
    ('v1.09', 435, 'CROSS', NULL),
    ('v1.09', 436, 'CROSS', NULL),
    ('v1.09', 437, 'CROSS', NULL),
    ('v1.09', 443, 'CROSS', NULL),
    ('v1.09', 444, 'CROSS', NULL),
    ('v1.09', 445, 'CROSS', NULL),
    ('v1.09', 446, 'CROSS', NULL),
    ('v1.09', 447, 'CROSS', NULL),
    ('v1.09', 448, 'CROSS', NULL),
    ('v1.09', 449, 'CROSS', NULL),
    ('v1.09', 450, 'CROSS', NULL),
    ('v1.09', 451, 'CROSS', NULL),
    ('v1.09', 452, 'CROSS', NULL),
    ('v1.09', 453, 'CROSS', NULL),
    ('v1.09', 454, 'CROSS', NULL),
    ('v1.09', 455, 'CROSS', NULL),
    ('v1.09', 456, 'CROSS', NULL),
    ('v1.09', 474, 'CROSS', NULL),
    ('v1.09', 475, 'CROSS', NULL),
    ('v1.09', 476, 'CROSS', NULL),
    ('v1.09', 477, 'CROSS', NULL),
    ('v1.09', 478, 'CROSS', NULL),
    ('v1.09', 479, 'CROSS', NULL),
    ('v1.09', 486, 'CROSS', NULL),
    ('v1.09', 487, 'CROSS', NULL),
    ('v1.09', 488, 'CROSS', NULL),
    ('v1.09', 489, 'CROSS', NULL),
    ('v1.09', 490, 'CROSS', NULL),
    ('v1.09', 491, 'CROSS', NULL),
    ('v1.09', 505, 'CROSS', NULL),
    ('v1.09', 506, 'CROSS', NULL),
    ('v1.09', 507, 'CROSS', NULL),
    ('v1.09', 508, 'CROSS', NULL),
    ('v1.09', 509, 'CROSS', NULL),
    ('v1.09', 510, 'CROSS', NULL),
    ('v1.09', 511, 'CROSS', NULL),
    ('v1.09', 512, 'CROSS', NULL),
    ('v1.09', 513, 'CROSS', NULL),
    ('v1.09', 514, 'CROSS', NULL),
    ('v1.09', 515, 'CROSS', NULL),
    ('v1.09', 516, 'CROSS', NULL),
    ('v1.09', 517, 'CROSS', NULL),
    ('v1.09', 518, 'CROSS', NULL),
    ('v1.09', 519, 'CROSS', NULL),
    ('v1.09', 520, 'CROSS', NULL),
    ('v1.09', 521, 'CROSS', NULL),
    ('v1.09', 522, 'CROSS', NULL),
    ('v1.09', 523, 'CROSS', NULL),
    ('v1.09', 524, 'CROSS', NULL),
    ('v1.09', 525, 'CROSS', NULL),
    ('v1.09', 526, 'CROSS', NULL),
    ('v1.09', 532, 'CROSS', NULL),
    ('v1.09', 533, 'CROSS', NULL),
    ('v1.09', 534, 'CROSS', NULL),
    ('v1.09', 535, 'CROSS', NULL),
    ('v1.09', 536, 'CROSS', NULL),
    ('v1.09', 537, 'CROSS', NULL),
    ('v1.09', 538, 'CROSS', NULL),
    ('v1.09', 539, 'CROSS', NULL),
    ('v1.09', 540, 'CROSS', NULL),
    ('v1.09', 541, 'CROSS', NULL),
    ('v1.09', 542, 'CROSS', NULL),
    ('v1.09', 543, 'CROSS', NULL),
    ('v1.09', 544, 'CROSS', NULL),
    ('v1.09', 545, 'CROSS', NULL),
    ('v1.09', 546, 'CROSS', NULL),
    ('v1.09', 547, 'CROSS', NULL),
    ('v1.09', 548, 'CROSS', NULL),
    ('v1.09', 549, 'CROSS', NULL),
    ('v1.09', 556, 'CROSS', NULL),
    ('v1.09', 557, 'CROSS', NULL),
    ('v1.09', 558, 'CROSS', NULL),
    ('v1.09', 559, 'CROSS', NULL),
    ('v1.09', 560, 'CROSS', NULL),
    ('v1.09', 561, 'CROSS', NULL),
    ('v1.09', 562, 'CROSS', NULL),
    ('v1.09', 563, 'CROSS', NULL),
    ('v1.09', 564, 'CROSS', NULL),
    ('v1.09', 565, 'CROSS', NULL),
    ('v1.09', 566, 'CROSS', NULL),
    ('v1.09', 567, 'CROSS', NULL),
    ('v1.09', 568, 'CROSS', NULL),
    ('v1.09', 569, 'CROSS', NULL),
    ('v1.09', 570, 'CROSS', NULL),
    ('v1.09', 571, 'CROSS', NULL),
    ('v1.09', 575, 'CROSS', NULL),
    ('v1.09', 576, 'CROSS', NULL),
    ('v1.09', 577, 'CROSS', NULL),
    ('v1.09', 578, 'CROSS', NULL),
    ('v1.09', 579, 'CROSS', NULL),
    ('v1.09', 580, 'CROSS', NULL),
    ('v1.09', 581, 'CROSS', NULL),
    ('v1.09', 584, 'CROSS', NULL),
    ('v1.09', 585, 'CROSS', NULL),
    ('v1.09', 586, 'CROSS', NULL),
    ('v1.09', 587, 'CROSS', NULL),
    ('v1.09', 588, 'CROSS', NULL),
    ('v1.09', 589, 'CROSS', NULL),
    ('v1.09', 590, 'CROSS', NULL),
    ('v1.09', 591, 'CROSS', NULL),
    ('v1.09', 592, 'CROSS', NULL),
    ('v1.09', 593, 'CROSS', NULL),
    ('v1.09', 594, 'CROSS', NULL),
    ('v1.09', 595, 'CROSS', NULL),
    ('v1.09', 596, 'CROSS', NULL),
    ('v1.09', 597, 'CROSS', NULL),
    ('v1.09', 598, 'CROSS', NULL),
    ('v1.09', 599, 'CROSS', NULL),
    ('v1.09', 600, 'CROSS', NULL),
    ('v1.09', 601, 'CROSS', NULL),
    ('v1.09', 602, 'CROSS', NULL),
    ('v1.09', 603, 'CROSS', NULL),
    ('v1.09', 604, 'CROSS', NULL),
    ('v1.09', 605, 'CROSS', NULL),
    ('v1.09', 606, 'CROSS', NULL),
    ('v1.09', 607, 'CROSS', NULL),
    ('v1.09', 608, 'CROSS', NULL),
    ('v1.09', 614, 'CROSS', NULL),
    ('v1.09', 615, 'CROSS', NULL),
    ('v1.09', 616, 'CROSS', NULL),
    ('v1.09', 617, 'CROSS', NULL),
    ('v1.09', 618, 'CROSS', NULL),
    ('v1.09', 619, 'CROSS', NULL),
    ('v1.09', 620, 'CROSS', NULL),
    ('v1.09', 621, 'CROSS', NULL),
    ('v1.09', 622, 'CROSS', NULL),
    ('v1.09', 623, 'CROSS', NULL),
    ('v1.09', 624, 'CROSS', NULL),
    ('v1.09', 625, 'CROSS', NULL),
    ('v1.09', 626, 'CROSS', NULL),
    ('v1.09', 627, 'CROSS', NULL),
    ('v1.09', 628, 'CROSS', NULL),
    ('v1.09', 629, 'CROSS', NULL),
    ('v1.09', 630, 'CROSS', NULL),
    ('v1.09', 631, 'CROSS', NULL),
    ('v1.09', 632, 'CROSS', NULL),
    ('v1.09', 633, 'CROSS', NULL),
    ('v1.09', 634, 'CROSS', NULL),
    ('v1.09', 635, 'CROSS', NULL),
    ('v1.09', 636, 'CROSS', NULL),
    ('v1.09', 637, 'CROSS', NULL),
    ('v1.09', 638, 'CROSS', NULL),
    ('v1.09', 639, 'CROSS', NULL),
    ('v1.09', 640, 'CROSS', NULL),
    ('v1.09', 641, 'CROSS', NULL),
    ('v1.09', 642, 'CROSS', NULL),
    ('v1.09', 643, 'CROSS', NULL),
    ('v1.09', 644, 'CROSS', NULL),
    ('v1.09', 645, 'CROSS', NULL),
    ('v1.09', 646, 'CROSS', NULL),
    ('v1.09', 647, 'CROSS', NULL),
    ('v1.09', 648, 'CROSS', NULL),
    ('v1.09', 649, 'CROSS', NULL),
    ('v1.09', 650, 'CROSS', NULL),
    ('v1.09', 651, 'CROSS', NULL),
    ('v1.09', 652, 'CROSS', NULL),
    ('v1.09', 653, 'CROSS', NULL),
    ('v1.09', 654, 'CROSS', NULL),
    ('v1.09', 655, 'CROSS', NULL),
    ('v1.09', 664, 'CROSS', NULL),
    ('v1.09', 665, 'CROSS', NULL),
    ('v1.09', 666, 'CROSS', NULL),
    ('v1.09', 667, 'CROSS', NULL),
    ('v1.09', 668, 'CROSS', NULL),
    ('v1.09', 669, 'CROSS', NULL),
    ('v1.09', 670, 'CROSS', NULL),
    ('v1.09', 671, 'CROSS', NULL),
    ('v1.09', 672, 'CROSS', NULL),
    ('v1.09', 678, 'CROSS', NULL),
    ('v1.09', 679, 'CROSS', NULL),
    ('v1.09', 680, 'CROSS', NULL),
    ('v1.09', 681, 'CROSS', NULL),
    ('v1.09', 682, 'CROSS', NULL),
    ('v1.09', 683, 'CROSS', NULL),
    ('v1.09', 684, 'CROSS', NULL),
    ('v1.09', 697, 'CROSS', NULL),
    ('v1.09', 698, 'CROSS', NULL),
    ('v1.09', 699, 'CROSS', NULL),
    ('v1.09', 700, 'CROSS', NULL),
    ('v1.09', 701, 'CROSS', NULL),
    ('v1.09', 702, 'CROSS', NULL),
    ('v1.09', 703, 'CROSS', NULL),
    ('v1.09', 704, 'CROSS', NULL),
    ('v1.09', 705, 'CROSS', NULL),
    ('v1.09', 706, 'CROSS', NULL),
    ('v1.09', 707, 'CROSS', NULL),
    ('v1.09', 708, 'CROSS', NULL),
    ('v1.09', 709, 'CROSS', NULL),
    ('v1.09', 710, 'CROSS', NULL),
    ('v1.09', 711, 'CROSS', NULL),
    ('v1.09', 712, 'CROSS', NULL),
    ('v1.09', 713, 'CROSS', NULL),
    ('v1.09', 714, 'CROSS', NULL),
    ('v1.09', 715, 'CROSS', NULL),
    ('v1.09', 716, 'CROSS', NULL),
    ('v1.09', 717, 'CROSS', NULL),
    ('v1.09', 718, 'CROSS', NULL),
    ('v1.09', 719, 'CROSS', NULL),
    ('v1.09', 720, 'CROSS', NULL),
    ('v1.09', 721, 'CROSS', NULL),
    ('v1.09', 724, 'CROSS', NULL),
    ('v1.09', 725, 'CROSS', NULL),
    ('v1.09', 739, 'CROSS', NULL),
    ('v1.09', 740, 'CROSS', NULL),
    ('v1.09', 741, 'CROSS', NULL),
    ('v1.09', 742, 'CROSS', NULL),
    ('v1.09', 753, 'CROSS', NULL),
    ('v1.09', 754, 'CROSS', NULL),
    ('v1.09', 755, 'CROSS', NULL),
    ('v1.09', 756, 'CROSS', NULL),
    ('v1.09', 757, 'CROSS', NULL),
    ('v1.09', 758, 'CROSS', NULL),
    ('v1.09', 759, 'CROSS', NULL),
    ('v1.09', 760, 'CROSS', NULL),
    ('v1.09', 761, 'CROSS', NULL),
    ('v1.09', 762, 'CROSS', NULL),
    ('v1.09', 763, 'CROSS', NULL),
    ('v1.09', 764, 'CROSS', NULL),
    ('v1.09', 774, 'CROSS', NULL),
    ('v1.09', 775, 'CROSS', NULL),
    ('v1.09', 798, 'CROSS', NULL),
    ('v1.09', 799, 'CROSS', NULL),
    ('v1.09', 800, 'CROSS', NULL),
    ('v1.09', 801, 'CROSS', NULL),
    ('v1.09', 802, 'CROSS', NULL),
    ('v1.09', 803, 'CROSS', NULL),
    ('v1.09', 804, 'CROSS', NULL),
    ('v1.09', 805, 'CROSS', NULL),
    ('v1.09', 806, 'CROSS', NULL),
    ('v1.09', 807, 'CROSS', NULL),
    ('v1.09', 808, 'CROSS', NULL),
    ('v1.09', 809, 'CROSS', NULL),
    ('v1.09', 810, 'CROSS', NULL),
    ('v1.09', 811, 'CROSS', NULL),
    ('v1.09', 812, 'CROSS', NULL),
    ('v1.09', 813, 'CROSS', NULL),
    ('v1.09', 814, 'CROSS', NULL),
    ('v1.09', 815, 'CROSS', NULL),
    ('v1.09', 816, 'CROSS', NULL),
    ('v1.09', 817, 'CROSS', NULL),
    ('v1.09', 818, 'CROSS', NULL),
    ('v1.09', 838, 'CROSS', NULL),
    ('v1.09', 839, 'CROSS', NULL),
    ('v1.09', 840, 'CROSS', NULL),
    ('v1.09', 841, 'CROSS', NULL),
    ('v1.09', 842, 'CROSS', NULL),
    ('v1.09', 843, 'CROSS', NULL),
    ('v1.09', 844, 'CROSS', NULL),
    ('v1.09', 845, 'CROSS', NULL),
    ('v1.09', 846, 'CROSS', NULL),
    ('v1.09', 847, 'CROSS', NULL),
    ('v1.09', 848, 'CROSS', NULL),
    ('v1.09', 849, 'CROSS', NULL),
    ('v1.09', 850, 'CROSS', NULL),
    ('v1.09', 857, 'CROSS', NULL),
    ('v1.09', 858, 'CROSS', NULL),
    ('v1.09', 859, 'CROSS', NULL),
    ('v1.09', 860, 'CROSS', NULL),
    ('v1.09', 861, 'CROSS', NULL),
    ('v1.09', 862, 'CROSS', NULL),
    ('v1.09', 863, 'CROSS', NULL),
    ('v1.09', 864, 'CROSS', NULL),
    ('v1.09', 865, 'CROSS', NULL),
    ('v1.09', 866, 'CROSS', NULL),
    ('v1.09', 867, 'CROSS', NULL),
    ('v1.09', 868, 'CROSS', NULL),
    ('v1.09', 869, 'CROSS', NULL),
    ('v1.09', 870, 'CROSS', NULL),
    ('v1.09', 871, 'CROSS', NULL),
    ('v1.09', 872, 'CROSS', NULL),
    ('v1.09', 873, 'CROSS', NULL),
    ('v1.09', 874, 'CROSS', NULL),
    ('v1.09', 875, 'CROSS', NULL),
    ('v1.09', 876, 'CROSS', NULL),
    ('v1.09', 877, 'CROSS', NULL),
    ('v1.09', 878, 'CROSS', NULL),
    ('v1.09', 879, 'CROSS', NULL),
    ('v1.09', 880, 'CROSS', NULL),
    ('v1.09', 881, 'CROSS', NULL),
    ('v1.09', 882, 'CROSS', NULL),
    ('v1.09', 883, 'CROSS', NULL),
    ('v1.09', 884, 'CROSS', NULL),
    ('v1.09', 885, 'CROSS', NULL),
    ('v1.09', 886, 'CROSS', NULL),
    ('v1.09', 887, 'CROSS', NULL),
    ('v1.09', 888, 'CROSS', NULL),
    ('v1.09', 889, 'CROSS', NULL),
    ('v1.09', 890, 'CROSS', NULL),
    ('v1.09', 891, 'CROSS', NULL),
    ('v1.09', 892, 'CROSS', NULL),
    ('v1.09', 893, 'CROSS', NULL),
    ('v1.09', 894, 'CROSS', NULL),
    ('v1.09', 895, 'CROSS', NULL),
    ('v1.09', 896, 'CROSS', NULL),
    ('v1.09', 897, 'CROSS', NULL),
    ('v1.09', 898, 'CROSS', NULL),
    ('v1.09', 901, 'CROSS', NULL),
    ('v1.09', 902, 'CROSS', NULL),
    ('v1.09', 903, 'CROSS', NULL),
    ('v1.09', 904, 'CROSS', NULL),
    ('v1.09', 905, 'CROSS', NULL),
    ('v1.09', 906, 'CROSS', NULL),
    ('v1.09', 907, 'CROSS', NULL),
    ('v1.09', 908, 'CROSS', NULL),
    ('v1.09', 909, 'CROSS', NULL),
    ('v1.09', 910, 'CROSS', NULL),
    ('v1.09', 911, 'CROSS', NULL),
    ('v1.09', 912, 'CROSS', NULL),
    ('v1.09', 913, 'CROSS', NULL),
    ('v1.09', 914, 'CROSS', NULL),
    ('v1.09', 915, 'CROSS', NULL),
    ('v1.09', 916, 'CROSS', NULL),
    ('v1.09', 917, 'CROSS', NULL),
    ('v1.09', 918, 'CROSS', NULL),
    ('v1.09', 919, 'CROSS', NULL),
    ('v1.09', 920, 'CROSS', NULL),
    ('v1.09', 921, 'CROSS', NULL),
    ('v1.09', 922, 'CROSS', NULL),
    ('v1.09', 923, 'CROSS', NULL),
    ('v1.09', 924, 'CROSS', NULL),
    ('v1.09', 925, 'CROSS', NULL),
    ('v1.09', 926, 'CROSS', NULL),
    ('v1.09', 927, 'CROSS', NULL),
    ('v1.09', 928, 'CROSS', NULL),
    ('v1.09', 929, 'CROSS', NULL),
    ('v1.09', 930, 'CROSS', NULL),
    ('v1.09', 931, 'CROSS', NULL),
    ('v1.09', 932, 'CROSS', NULL),
    ('v1.09', 933, 'CROSS', NULL),
    ('v1.09', 934, 'CROSS', NULL),
    ('v1.09', 935, 'CROSS', NULL),
    ('v1.09', 936, 'CROSS', NULL),
    ('v1.09', 937, 'CROSS', NULL),
    ('v1.09', 938, 'CROSS', NULL),
    ('v1.09', 939, 'CROSS', NULL),
    ('v1.09', 940, 'CROSS', NULL),
    ('v1.09', 941, 'CROSS', NULL),
    ('v1.09', 942, 'CROSS', NULL),
    ('v1.09', 943, 'CROSS', NULL),
    ('v1.09', 944, 'CROSS', NULL),
    ('v1.09', 945, 'CROSS', NULL),
    ('v1.09', 946, 'CROSS', NULL),
    ('v1.09', 947, 'CROSS', NULL),
    ('v1.09', 948, 'CROSS', NULL),
    ('v1.09', 949, 'CROSS', NULL),
    ('v1.09', 950, 'CROSS', NULL),
    ('v1.09', 951, 'CROSS', NULL),
    ('v1.09', 952, 'CROSS', NULL),
    ('v1.09', 953, 'CROSS', NULL),
    ('v1.09', 954, 'CROSS', NULL),
    ('v1.09', 955, 'CROSS', NULL),
    ('v1.09', 956, 'CROSS', NULL),
    ('v1.09', 957, 'CROSS', NULL),
    ('v1.09', 958, 'CROSS', NULL),
    ('v1.09', 959, 'CROSS', NULL),
    ('v1.09', 960, 'CROSS', NULL),
    ('v1.09', 961, 'CROSS', NULL),
    ('v1.09', 962, 'CROSS', NULL),
    ('v1.09', 963, 'CROSS', NULL),
    ('v1.09', 964, 'CROSS', NULL),
    ('v1.09', 965, 'CROSS', NULL),
    ('v1.09', 966, 'CROSS', NULL),
    ('v1.09', 967, 'CROSS', NULL),
    ('v1.09', 968, 'CROSS', NULL),
    ('v1.09', 982, 'CROSS', NULL),
    ('v1.09', 983, 'CROSS', NULL),
    ('v1.09', 990, 'CROSS', NULL),
    ('v1.09', 991, 'CROSS', NULL),
    ('v1.09', 992, 'CROSS', NULL),
    ('v1.09', 993, 'CROSS', NULL),
    ('v1.09', 994, 'CROSS', NULL),
    ('v1.09', 995, 'CROSS', NULL),
    ('v1.09', 996, 'CROSS', NULL),
    ('v1.09', 997, 'CROSS', NULL),
    ('v1.09', 998, 'CROSS', NULL),
    ('v1.09', 1033, 'CROSS', NULL),
    ('v1.09', 1034, 'CROSS', NULL),
    ('v1.09', 1035, 'CROSS', NULL),
    ('v1.09', 1036, 'CROSS', NULL),
    ('v1.09', 1037, 'CROSS', NULL),
    ('v1.09', 1038, 'CROSS', NULL),
    ('v1.09', 1039, 'CROSS', NULL),
    ('v1.09', 1040, 'CROSS', NULL),
    ('v1.09', 1041, 'CROSS', NULL),
    ('v1.09', 1042, 'CROSS', NULL),
    ('v1.09', 1043, 'CROSS', NULL),
    ('v1.09', 1044, 'CROSS', NULL),
    ('v1.09', 1045, 'CROSS', NULL),
    ('v1.09', 1046, 'CROSS', NULL),
    ('v1.09', 1047, 'CROSS', NULL),
    ('v1.09', 1048, 'CROSS', NULL),
    ('v1.09', 1049, 'CROSS', NULL),
    ('v1.09', 1050, 'CROSS', NULL),
    ('v1.09', 1051, 'CROSS', NULL),
    ('v1.09', 1052, 'CROSS', NULL),
    ('v1.09', 1053, 'CROSS', NULL),
    ('v1.09', 1054, 'CROSS', NULL),
    ('v1.09', 1055, 'CROSS', NULL),
    ('v1.09', 1056, 'CROSS', NULL),
    ('v1.09', 1057, 'CROSS', NULL),
    ('v1.09', 1058, 'CROSS', NULL),
    ('v1.09', 1059, 'CROSS', NULL),
    ('v1.09', 1060, 'CROSS', NULL),
    ('v1.09', 1061, 'CROSS', NULL),
    ('v1.09', 1062, 'CROSS', NULL),
    ('v1.09', 1063, 'CROSS', NULL),
    ('v1.09', 1064, 'CROSS', NULL),
    ('v1.09', 1065, 'CROSS', NULL),
    ('v1.09', 1066, 'CROSS', NULL),
    ('v1.09', 1067, 'CROSS', NULL),
    ('v1.09', 1068, 'CROSS', NULL),
    ('v1.09', 1069, 'CROSS', NULL),
    ('v1.09', 1070, 'CROSS', NULL),
    ('v1.09', 1071, 'CROSS', NULL),
    ('v1.09', 1072, 'CROSS', NULL),
    ('v1.09', 1073, 'CROSS', NULL),
    ('v1.09', 1074, 'CROSS', NULL),
    ('v1.09', 1075, 'CROSS', NULL),
    ('v1.09', 1076, 'CROSS', NULL),
    ('v1.09', 1077, 'CROSS', NULL),
    ('v1.09', 1078, 'CROSS', NULL),
    ('v1.09', 1079, 'CROSS', NULL),
    ('v1.09', 1080, 'CROSS', NULL),
    ('v1.09', 1081, 'CROSS', NULL),
    ('v1.09', 1082, 'CROSS', NULL),
    ('v1.09', 1083, 'CROSS', NULL),
    ('v1.09', 1084, 'CROSS', NULL),
    ('v1.09', 1085, 'CROSS', NULL),
    ('v1.09', 1090, 'CROSS', NULL),
    ('v1.09', 1091, 'CROSS', NULL),
    ('v1.09', 1092, 'CROSS', NULL),
    ('v1.09', 1093, 'CROSS', NULL),
    ('v1.09', 1094, 'CROSS', NULL),
    ('v1.09', 1095, 'CROSS', NULL),
    ('v1.09', 1096, 'CROSS', NULL),
    ('v1.09', 1097, 'CROSS', NULL),
    ('v1.09', 1098, 'CROSS', NULL),
    ('v1.09', 1099, 'CROSS', NULL),
    ('v1.09', 1100, 'CROSS', NULL),
    ('v1.09', 1101, 'CROSS', NULL),
    ('v1.09', 1102, 'CROSS', NULL),
    ('v1.09', 1114, 'CROSS', NULL),
    ('v1.09', 1115, 'CROSS', NULL),
    ('v1.09', 1116, 'CROSS', NULL),
    ('v1.09', 1117, 'CROSS', NULL),
    ('v1.09', 1118, 'CROSS', NULL),
    ('v1.09', 1119, 'CROSS', NULL),
    ('v1.09', 1120, 'CROSS', NULL),
    ('v1.09', 1121, 'CROSS', NULL),
    ('v1.09', 1122, 'CROSS', NULL),
    ('v1.09', 1123, 'CROSS', NULL),
    ('v1.09', 1124, 'CROSS', NULL),
    ('v1.09', 1132, 'CROSS', NULL),
    ('v1.09', 1133, 'CROSS', NULL),
    ('v1.09', 1134, 'CROSS', NULL),
    ('v1.09', 1135, 'CROSS', NULL),
    ('v1.09', 1136, 'CROSS', NULL),
    ('v1.09', 1137, 'CROSS', NULL),
    ('v1.09', 1138, 'CROSS', NULL),
    ('v1.09', 1139, 'CROSS', NULL),
    ('v1.09', 1140, 'CROSS', NULL),
    ('v1.09', 1141, 'CROSS', NULL),
    ('v1.09', 1142, 'CROSS', NULL),
    ('v1.09', 1143, 'CROSS', NULL),
    ('v1.09', 1144, 'CROSS', NULL),
    ('v1.09', 1145, 'CROSS', NULL),
    ('v1.09', 1146, 'CROSS', NULL),
    ('v1.09', 1147, 'CROSS', NULL),
    ('v1.09', 1148, 'CROSS', NULL),
    ('v1.09', 1151, 'CROSS', NULL),
    ('v1.09', 1152, 'CROSS', NULL),
    ('v1.09', 1153, 'CROSS', NULL),
    ('v1.09', 1154, 'CROSS', NULL),
    ('v1.09', 1155, 'CROSS', NULL),
    ('v1.09', 1156, 'CROSS', NULL),
    ('v1.09', 1157, 'CROSS', NULL),
    ('v1.09', 1158, 'CROSS', NULL),
    ('v1.09', 1159, 'CROSS', NULL),
    ('v1.09', 1160, 'CROSS', NULL),
    ('v1.09', 1161, 'CROSS', NULL),
    ('v1.09', 1162, 'CROSS', NULL),
    ('v1.09', 1163, 'CROSS', NULL),
    ('v1.09', 1165, 'CROSS', NULL),
    ('v1.09', 1166, 'CROSS', NULL),
    ('v1.09', 1167, 'CROSS', NULL),
    ('v1.09', 1168, 'CROSS', NULL),
    ('v1.09', 1169, 'CROSS', NULL),
    ('v1.09', 1170, 'CROSS', NULL),
    ('v1.09', 1171, 'CROSS', NULL),
    ('v1.09', 1172, 'CROSS', NULL),
    ('v1.09', 1173, 'CROSS', NULL),
    ('v1.09', 1174, 'CROSS', NULL),
    ('v1.09', 1175, 'CROSS', NULL),
    ('v1.09', 1176, 'CROSS', NULL),
    ('v1.09', 1177, 'CROSS', NULL),
    ('v1.09', 1179, 'CROSS', NULL),
    ('v1.09', 1180, 'CROSS', NULL),
    ('v1.09', 1181, 'CROSS', NULL),
    ('v1.09', 1182, 'CROSS', NULL),
    ('v1.09', 1183, 'CROSS', NULL),
    ('v1.09', 1184, 'CROSS', NULL),
    ('v1.09', 1185, 'CROSS', NULL),
    ('v1.09', 1186, 'CROSS', NULL),
    ('v1.09', 1187, 'CROSS', NULL),
    ('v1.09', 1188, 'CROSS', NULL),
    ('v1.09', 1189, 'CROSS', NULL),
    ('v1.09', 1190, 'CROSS', NULL),
    ('v1.09', 1191, 'CROSS', NULL),
    ('v1.09', 1192, 'CROSS', NULL),
    ('v1.09', 1193, 'CROSS', NULL),
    ('v1.09', 1194, 'CROSS', NULL),
    ('v1.09', 1195, 'CROSS', NULL),
    ('v1.09', 1196, 'CROSS', NULL),
    ('v1.09', 1197, 'CROSS', NULL),
    ('v1.09', 1198, 'CROSS', NULL),
    ('v1.09', 1199, 'CROSS', NULL),
    ('v1.09', 1200, 'CROSS', NULL),
    ('v1.09', 1201, 'CROSS', NULL),
    ('v1.09', 1202, 'CROSS', NULL),
    ('v1.09', 1203, 'CROSS', NULL),
    ('v1.09', 1204, 'CROSS', NULL),
    ('v1.09', 1205, 'CROSS', NULL),
    ('v1.09', 1206, 'CROSS', NULL),
    ('v1.09', 1207, 'CROSS', NULL),
    ('v1.09', 1208, 'CROSS', NULL),
    ('v1.09', 1209, 'CROSS', NULL),
    ('v1.09', 1210, 'CROSS', NULL),
    ('v1.09', 1211, 'CROSS', NULL),
    ('v1.09', 1212, 'CROSS', NULL),
    ('v1.09', 1213, 'CROSS', NULL),
    ('v1.09', 1214, 'CROSS', NULL),
    ('v1.09', 1268, 'EXISTS', 'Infinity uses a slightly earlier draft, the middle part is a bit different, but the rest is the same.'),
    ('v1.09', 1272, 'EXISTS', NULL), -- Description supplied by the unlock change below.
    ('v1.09', 1276, 'EXISTS', NULL),
    ('v1.09', 1286, 'EXISTS', NULL),
    ('v1.09', 1553, 'CROSS', NULL),
    ('v1.09', 1554, 'CROSS', NULL),
    ('v1.09', 1555, 'CROSS', NULL),
    ('v1.09', 1556, 'CROSS', NULL),
    ('v1.09', 1557, 'CROSS', NULL),
    ('v1.09', 1558, 'CROSS', NULL),
    ('v1.09', 1559, 'CROSS', NULL),
    ('v1.09', 1560, 'CROSS', NULL),
    ('v1.09', 1561, 'CROSS', NULL),
    ('v1.09', 1568, 'CROSS', NULL),
    ('v1.09', 1569, 'CROSS', NULL),
    ('v1.09', 1570, 'CROSS', NULL),
    ('v1.09', 1575, 'CROSS', NULL),
    ('v1.09', 1576, 'CROSS', NULL),
    ('v1.09', 1577, 'CROSS', NULL),
    ('v1.09', 1579, 'CROSS', NULL),
    ('v1.09', 1580, 'CROSS', NULL),
    ('v1.09', 1581, 'CROSS', NULL),
    ('v1.09', 1587, 'CROSS', NULL),
    ('v1.09', 1588, 'CROSS', NULL),
    ('v1.09', 1589, 'CROSS', NULL),
    ('v1.09', 1594, 'CROSS', NULL),
    ('v1.09', 1595, 'CROSS', NULL),
    ('v1.09', 1596, 'CROSS', NULL),
    ('v1.09', 1618, 'CROSS', NULL),
    ('v1.09', 1619, 'CROSS', NULL),
    ('v1.09', 1620, 'CROSS', NULL),
    ('v1.09', 1635, 'CROSS', NULL),
    ('v1.09', 1636, 'CROSS', NULL),
    ('v1.09', 1637, 'CROSS', NULL),
    ('v1.09', 1643, 'CROSS', NULL),
    ('v1.09', 1644, 'CROSS', NULL),
    ('v1.09', 1645, 'CROSS', NULL),
    ('v1.09', 2107, 'CROSS', NULL),
    ('v1.09', 2108, 'CROSS', NULL),
    ('v1.09', 2109, 'CROSS', NULL),
    ('v1.09', 2112, 'CROSS', NULL),
    ('v1.09', 2113, 'CROSS', NULL),
    ('v1.09', 2114, 'CROSS', NULL),
    ('v1.09', 2115, 'CROSS', NULL),
    ('v1.09', 2116, 'CROSS', NULL),
    ('v1.09', 2117, 'CROSS', NULL),
    ('v1.09', 2118, 'CROSS', NULL),
    ('v1.09', 2119, 'CROSS', NULL),
    ('v1.09', 2120, 'CROSS', NULL),
    ('v1.09', 2139, 'CROSS', NULL),
    ('v1.09', 2215, 'CROSS', NULL),
    ('v1.09', 2250, 'CROSS', NULL),
    ('v1.09', 2251, 'CROSS', NULL),
    ('v1.09', 2319, 'CROSS', NULL),
    ('v1.09', 2320, 'CROSS', NULL),
    ('v1.09', 2321, 'CROSS', NULL),
    ('v1.09', 2322, 'CROSS', NULL),
    ('v1.09', 2323, 'CROSS', NULL),
    ('v1.09', 2324, 'CROSS', NULL),
    ('v1.09', 2325, 'CROSS', NULL),
    ('v1.09', 2326, 'CROSS', NULL),
    ('v1.09', 2327, 'CROSS', NULL),
    ('v1.09', 2378, 'CROSS', NULL),
    ('v1.09', 2379, 'CROSS', NULL),
    ('v1.09', 2380, 'CROSS', NULL),
    ('v1.09', 2381, 'CROSS', NULL),
    ('v1.09', 2382, 'CROSS', NULL),
    ('v1.09', 2401, 'CROSS', NULL),
    ('v1.09', 2402, 'CROSS', NULL),
    ('v1.09', 2403, 'CROSS', NULL),
    ('v1.09', 2404, 'CROSS', NULL),
    ('v1.09', 2405, 'CROSS', NULL),
    ('v1.09', 2406, 'CROSS', NULL),
    ('v1.09', 2407, 'CROSS', NULL),
    ('v1.09', 2433, 'CROSS', NULL),
    ('v1.09', 2434, 'CROSS', NULL),
    ('v1.09', 2435, 'CROSS', NULL),
    ('v1.09', 2464, 'CROSS', NULL),
    ('v1.09', 2465, 'CROSS', NULL),
    ('v1.09', 2466, 'CROSS', NULL),
    ('v1.09', 2467, 'CROSS', NULL),
    ('v1.09', 2468, 'CROSS', NULL),
    ('v1.09', 2503, 'CROSS', NULL),
    ('v1.09', 2505, 'CROSS', NULL),
    ('v1.09', 2574, 'CROSS', NULL),
    ('v1.09', 2974, 'INSERT', NULL),
    ('v1.09', 2975, 'INSERT', NULL),
    ('v1.09', 2976, 'INSERT', NULL),
    ('v1.09', 2977, 'INSERT', NULL),
    ('v1.09', 2979, 'EXISTS', NULL),
    ('v1.09', 2983, 'INSERT', NULL),
    ('v1.09', 2984, 'EXISTS', NULL),
    ('v1.09', 2988, 'INSERT', NULL),
    ('v1.09', 3003, 'INSERT', NULL),
    ('v1.09', 3006, 'EXISTS', NULL),
    ('v1.09', 3012, 'INSERT', NULL),
    ('v1.09', 3017, 'EXISTS', NULL),
    ('v1.09', 3026, 'INSERT', NULL),
    ('v1.09', 3036, 'INSERT', NULL),
    ('v1.09', 3039, 'EXISTS', NULL),
    ('v1.09', 3046, 'INSERT', NULL),
    ('v1.09', 3047, 'INSERT', NULL),
    ('v1.09', 3048, 'INSERT', NULL),
    ('v1.09', 3050, 'INSERT', NULL),
    ('v1.09', 3054, 'EXISTS', NULL),
    ('v1.09', 3055, 'INSERT', NULL),
    ('v1.09', 3058, 'INSERT', NULL),
    ('v1.09', 3065, 'EXISTS', NULL),
    ('v1.09', 3066, 'INSERT', NULL),
    ('v1.09', 3071, 'INSERT', NULL),
    ('v1.09', 3087, 'EXISTS', NULL),
    ('v1.09', 3108, 'EXISTS', NULL),
    ('v1.09', 3111, 'INSERT', NULL),
    ('v1.09', 3113, 'INSERT', NULL),
    ('v1.09', 3117, 'EXISTS', NULL),
    ('v1.09', 3127, 'CROSS', NULL),
    ('v1.09', 3130, 'INSERT', NULL),
    ('v1.09', 3131, 'CROSS', NULL),
    ('v1.09', 3132, 'CROSS', NULL),
    ('v1.09', 3145, 'CROSS', NULL),
    ('v1.09', 3146, 'INSERT', NULL),
    ('v1.09', 3148, 'CROSS', NULL),
    ('v1.09', 3149, 'CROSS', NULL),
    ('v1.09', 3150, 'CROSS', NULL),
    ('v1.09', 3151, 'CROSS', NULL),
    ('v1.09', 3152, 'CROSS', NULL),
    ('v1.09', 3153, 'CROSS', NULL),
    ('v1.09', 3154, 'CROSS', NULL),
    ('v1.09', 3155, 'CROSS', NULL),
    ('v1.09', 3156, 'CROSS', NULL),
    ('v1.09', 3157, 'CROSS', NULL),
    ('v1.09', 3158, 'CROSS', NULL),
    ('v1.09', 3160, 'CROSS', NULL),
    ('v1.09', 3161, 'CROSS', NULL),
    ('v1.09', 3187, 'CROSS', NULL),
    ('v1.09', 3188, 'CROSS', NULL),
    ('v1.09', 3189, 'CROSS', NULL),
    ('v1.09', 3190, 'CROSS', NULL),
    ('v1.09', 3191, 'CROSS', NULL),
    ('v1.09', 3192, 'CROSS', NULL),
    ('v1.09', 3194, 'CROSS', NULL),
    ('v1.09', 3196, 'CROSS', NULL),
    ('v1.09', 3197, 'CROSS', NULL),
    ('v1.09', 3198, 'CROSS', NULL),
    ('v1.09', 3199, 'CROSS', NULL),
    ('v1.09', 3200, 'CROSS', NULL),
    ('v1.09', 3201, 'CROSS', NULL),
    ('v1.09', 3202, 'CROSS', NULL),
    ('v1.09', 3206, 'INSERT', NULL),
    ('v1.09', 3207, 'CROSS', NULL),
    ('v1.09', 3208, 'CROSS', NULL),
    ('v1.09', 3209, 'CROSS', NULL),
    ('v1.09', 3210, 'CROSS', NULL),
    ('v1.09', 3211, 'CROSS', NULL),
    ('v1.09', 3212, 'CROSS', NULL),
    ('v1.09', 3213, 'CROSS', NULL),
    ('v1.09', 3214, 'INSERT', NULL),
    ('v1.09', 3215, 'CROSS', NULL),
    ('v1.09', 3216, 'CROSS', NULL),
    ('v1.09', 3217, 'CROSS', NULL),
    ('v1.09', 3218, 'CROSS', NULL),
    ('v1.09', 3219, 'CROSS', NULL),
    ('v1.09', 3220, 'CROSS', NULL),
    ('v1.09', 3221, 'INSERT', NULL),
    ('v1.09', 3222, 'CROSS', NULL),
    ('v1.09', 3223, 'CROSS', NULL),
    ('v1.09', 3224, 'CROSS', 'The same pattern is also available separately as D10.'),
    ('v1.09', 3225, 'CROSS', NULL),
    ('v1.09', 3227, 'CROSS', NULL),
    ('v1.09', 3252, 'CROSS', NULL),
    ('v1.09', 3253, 'CROSS', NULL),
    ('v1.09', 3254, 'CROSS', NULL),
    ('v1.09', 3255, 'CROSS', NULL),
    ('v1.09', 3256, 'CROSS', 'Some kind of hidden chart from NX, no other info.'),
    ('v1.09', 3257, 'CROSS', NULL),
    ('v1.09', 3258, 'CROSS', NULL),
    ('v1.09', 3518, 'CROSS', NULL),
    ('v1.09', 3519, 'CROSS', NULL),
    ('v1.09', 3521, 'CROSS', NULL),
    ('v1.09', 3522, 'CROSS', NULL),
    ('v1.09', 3523, 'CROSS', NULL),
    ('v1.09', 3524, 'CROSS', NULL),
    ('v1.09', 3525, 'CROSS', NULL),
    ('v1.09', 3526, 'CROSS', NULL),
    ('v1.09', 3527, 'CROSS', NULL),
    ('v1.09', 3529, 'CROSS', NULL),
    ('v1.09', 3531, 'CROSS', NULL),
    ('v1.09', 3532, 'INSERT', NULL),
    ('v1.09', 3533, 'CROSS', NULL),
    ('v1.09', 3534, 'CROSS', NULL),
    ('v1.09', 3539, 'CROSS', NULL),
    ('v1.09', 3540, 'CROSS', NULL),
    ('v1.09', 3541, 'CROSS', NULL),
    ('v1.09', 3542, 'CROSS', NULL),
    ('v1.09', 3543, 'CROSS', NULL),
    ('v1.09', 3544, 'CROSS', NULL),
    ('v1.09', 3545, 'CROSS', NULL),
    ('v1.09', 3546, 'CROSS', NULL),
    ('v1.09', 3547, 'CROSS', NULL),
    ('v1.09', 3548, 'CROSS', NULL),
    ('v1.09', 3550, 'CROSS', NULL),
    ('v1.09', 3551, 'CROSS', NULL),
    ('v1.09', 3552, 'CROSS', NULL),
    ('v1.09', 3553, 'CROSS', NULL),
    ('v1.09', 3554, 'CROSS', NULL),
    ('v1.09', 3555, 'CROSS', NULL),
    ('v1.09', 3556, 'CROSS', NULL),
    ('v1.09', 3557, 'REVIVE', NULL), -- The modeled PRO Easy S1 is excluded at v1.03.
    ('v1.09', 3558, 'CROSS', NULL),
    ('v1.09', 3559, 'CROSS', NULL),
    ('v1.09', 3561, 'CROSS', NULL),
    -- #3562/#3563 are documented NX2 beta charts, never playable in releases.
    ('v1.09', 3565, 'CROSS', NULL),
    ('v1.09', 3566, 'CROSS', NULL),
    ('v1.09', 3569, 'INSERT', NULL),
    ('v1.09', 3570, 'INSERT', NULL),
    ('v1.09', 3571, 'INSERT', NULL),
    ('v1.09', 3572, 'CROSS', NULL),
    ('v1.09', 3573, 'CROSS', NULL),
    ('v1.09', 3577, 'EXISTS', NULL),
    ('v1.09', 3578, 'CROSS', NULL),
    ('v1.09', 3579, 'CROSS', NULL),
    ('v1.09', 3581, 'INSERT', NULL),
    ('v1.09', 3582, 'CROSS', NULL),
    ('v1.09', 3583, 'CROSS', NULL),
    ('v1.09', 3584, 'CROSS', NULL),
    ('v1.09', 3585, 'CROSS', NULL),
    ('v1.09', 3586, 'CROSS', NULL),
    ('v1.09', 3587, 'CROSS', NULL),
    ('v1.09', 3589, 'INSERT', NULL),
    ('v1.09', 3592, 'INSERT', NULL),
    ('v1.09', 3593, 'CROSS', NULL),
    ('v1.09', 3595, 'CROSS', NULL),
    ('v1.09', 3596, 'CROSS', NULL),
    ('v1.09', 3598, 'CROSS', NULL),
    ('v1.09', 3614, 'EXISTS', NULL),
    ('v1.09', 3622, 'REVIVE', NULL), -- Present again after the v1.03 removal.
    ('v1.09', 3651, 'INSERT', NULL),
    ('v1.09', 3652, 'INSERT', NULL),
    ('v1.09', 3685, 'EXISTS', NULL),
    ('v1.09', 3694, 'INSERT', NULL),
    ('v1.09', 3725, 'EXISTS', NULL),
    ('v1.09', 3726, 'CROSS', NULL),
    ('v1.09', 3727, 'CROSS', NULL),
    ('v1.09', 3728, 'CROSS', NULL),
    ('v1.09', 3729, 'CROSS', NULL),
    ('v1.09', 3730, 'CROSS', NULL),
    ('v1.09', 3731, 'CROSS', NULL),
    ('v1.09', 3732, 'CROSS', NULL),
    ('v1.09', 3733, 'CROSS', NULL),
    ('v1.09', 3734, 'CROSS', NULL),
    ('v1.09', 3735, 'CROSS', NULL),
    ('v1.09', 3736, 'CROSS', NULL),
    ('v1.09', 3737, 'CROSS', NULL),
    ('v1.09', 3738, 'CROSS', NULL),
    ('v1.09', 3739, 'CROSS', NULL),
    ('v1.09', 3740, 'CROSS', NULL),
    ('v1.09', 3741, 'CROSS', NULL),
    ('v1.09', 3742, 'CROSS', NULL),
    ('v1.09', 3743, 'CROSS', NULL),
    ('v1.09', 3744, 'CROSS', NULL),
    ('v1.09', 3745, 'CROSS', NULL),
    ('v1.09', 3746, 'CROSS', NULL),
    ('v1.09', 3747, 'CROSS', NULL),
    ('v1.09', 3750, 'CROSS', NULL),
    ('v1.09', 3751, 'CROSS', NULL),
    ('v1.09', 3753, 'CROSS', NULL),
    ('v1.09', 3754, 'CROSS', NULL),
    ('v1.09', 3755, 'CROSS', NULL),
    ('v1.09', 3756, 'CROSS', NULL),
    ('v1.09', 3757, 'CROSS', NULL),
    ('v1.09', 3758, 'CROSS', NULL),
    ('v1.09', 3759, 'CROSS', NULL),
    ('v1.09', 3760, 'CROSS', NULL),
    ('v1.09', 3761, 'CROSS', NULL),
    ('v1.09', 3762, 'CROSS', NULL),
    ('v1.09', 3763, 'CROSS', 'From "IMPENETRABLE DEFENSES"'),
    ('v1.09', 3765, 'EXISTS', 'REDUX'),
    ('v1.09', 3766, 'CROSS', NULL),
    ('v1.09', 3767, 'CROSS', NULL),
    ('v1.09', 3768, 'CROSS', NULL),
    ('v1.09', 3769, 'CROSS', NULL),
    ('v1.09', 3771, 'CROSS', NULL),
    ('v1.09', 3774, 'CROSS', NULL),
    ('v1.09', 3775, 'CROSS', NULL),
    ('v1.09', 3776, 'CROSS', NULL),
    ('v1.09', 3777, 'CROSS', NULL),
    ('v1.09', 3778, 'CROSS', NULL),
    ('v1.09', 3779, 'CROSS', NULL),
    ('v1.09', 3780, 'CROSS', NULL),
    ('v1.09', 3781, 'CROSS', NULL),
    ('v1.09', 3782, 'CROSS', NULL),
    ('v1.09', 3783, 'CROSS', NULL),
    ('v1.09', 3784, 'CROSS', NULL),
    ('v1.09', 3785, 'CROSS', NULL),
    ('v1.09', 3786, 'CROSS', NULL),
    ('v1.09', 3787, 'CROSS', NULL),
    ('v1.09', 3796, 'CROSS', NULL),
    ('v1.09', 3797, 'CROSS', NULL),
    ('v1.09', 3798, 'CROSS', NULL),
    ('v1.09', 3799, 'CROSS', NULL),
    ('v1.09', 3800, 'CROSS', NULL),
    ('v1.09', 3801, 'CROSS', NULL),
    ('v1.09', 3802, 'CROSS', NULL),
    ('v1.09', 3803, 'CROSS', NULL),
    ('v1.09', 3804, 'CROSS', NULL),
    ('v1.09', 3805, 'CROSS', NULL),
    ('v1.09', 3806, 'CROSS', NULL),
    ('v1.09', 3807, 'CROSS', NULL),
    ('v1.09', 3808, 'CROSS', NULL),
    ('v1.09', 3809, 'CROSS', NULL),
    ('v1.09', 3810, 'CROSS', NULL),
    ('v1.09', 3811, 'CROSS', NULL),
    ('v1.09', 3812, 'CROSS', NULL),
    ('v1.09', 3813, 'CROSS', NULL),
    ('v1.09', 3814, 'CROSS', NULL),
    ('v1.09', 3815, 'CROSS', NULL),
    ('v1.09', 3816, 'CROSS', NULL),
    ('v1.09', 3817, 'CROSS', NULL),
    ('v1.09', 3818, 'CROSS', NULL),
    ('v1.09', 3819, 'CROSS', NULL),
    ('v1.09', 3820, 'CROSS', NULL),
    ('v1.09', 3821, 'CROSS', NULL),
    ('v1.09', 3822, 'CROSS', NULL),
    ('v1.09', 3823, 'CROSS', NULL),
    ('v1.09', 3824, 'CROSS', NULL),
    ('v1.09', 3825, 'CROSS', NULL),
    ('v1.09', 3826, 'CROSS', NULL),
    ('v1.09', 3827, 'CROSS', NULL),
    ('v1.09', 3828, 'CROSS', NULL),
    ('v1.09', 3829, 'CROSS', NULL),
    ('v1.09', 3830, 'CROSS', NULL),
    ('v1.09', 3831, 'CROSS', NULL),
    ('v1.09', 3832, 'INSERT', NULL),
    ('v1.09', 3833, 'CROSS', NULL),
    ('v1.09', 3834, 'CROSS', NULL),
    ('v1.09', 3835, 'CROSS', NULL),
    ('v1.09', 3836, 'CROSS', NULL),
    ('v1.09', 3837, 'CROSS', NULL),
    ('v1.09', 3838, 'CROSS', NULL),
    ('v1.09', 3839, 'CROSS', NULL),
    ('v1.09', 3840, 'CROSS', NULL),
    ('v1.09', 3841, 'CROSS', NULL),
    ('v1.09', 3842, 'CROSS', NULL),
    ('v1.09', 3843, 'CROSS', NULL),
    ('v1.09', 3844, 'CROSS', NULL),
    ('v1.09', 3845, 'CROSS', NULL),
    ('v1.09', 3846, 'CROSS', NULL),
    ('v1.09', 3847, 'CROSS', NULL),
    ('v1.09', 3848, 'CROSS', NULL),
    ('v1.09', 3849, 'CROSS', NULL),
    ('v1.09', 3850, 'CROSS', NULL),
    ('v1.09', 3851, 'CROSS', NULL),
    ('v1.09', 3852, 'CROSS', NULL),
    ('v1.09', 3853, 'CROSS', NULL),
    ('v1.09', 3854, 'CROSS', NULL),
    ('v1.09', 3855, 'CROSS', NULL),
    ('v1.09', 3856, 'CROSS', NULL),
    ('v1.09', 3857, 'CROSS', NULL),
    ('v1.09', 3858, 'CROSS', NULL),
    ('v1.09', 3859, 'CROSS', NULL),
    ('v1.09', 3860, 'CROSS', NULL),
    ('v1.09', 3861, 'CROSS', NULL),
    ('v1.09', 3862, 'CROSS', NULL),
    ('v1.09', 3863, 'CROSS', NULL),
    ('v1.09', 3864, 'CROSS', NULL),
    ('v1.09', 3865, 'CROSS', NULL),
    ('v1.09', 3866, 'INSERT', NULL),
    ('v1.09', 3867, 'CROSS', NULL),
    ('v1.09', 3868, 'CROSS', NULL),
    ('v1.09', 3869, 'CROSS', NULL),
    ('v1.09', 3870, 'CROSS', NULL),
    ('v1.09', 3871, 'CROSS', NULL),
    ('v1.09', 3872, 'CROSS', NULL),
    ('v1.09', 3873, 'CROSS', NULL),
    ('v1.09', 3874, 'CROSS', NULL),
    ('v1.09', 3875, 'CROSS', NULL),
    ('v1.09', 3876, 'CROSS', NULL),
    ('v1.09', 3877, 'CROSS', NULL),
    ('v1.09', 3878, 'CROSS', NULL),
    ('v1.09', 3879, 'CROSS', NULL),
    ('v1.09', 3880, 'CROSS', NULL),
    ('v1.09', 3881, 'CROSS', NULL),
    ('v1.09', 3882, 'CROSS', NULL),
    ('v1.09', 3883, 'CROSS', NULL),
    ('v1.09', 3884, 'CROSS', NULL),
    ('v1.09', 3885, 'CROSS', NULL),
    ('v1.09', 3886, 'CROSS', NULL),
    ('v1.09', 3887, 'CROSS', NULL),
    ('v1.09', 3888, 'CROSS', NULL),
    ('v1.09', 3889, 'CROSS', NULL),
    ('v1.09', 3890, 'CROSS', NULL),
    ('v1.09', 3891, 'CROSS', NULL),
    ('v1.09', 3892, 'EXISTS', NULL),
    ('v1.09', 3893, 'CROSS', NULL),
    ('v1.09', 3894, 'CROSS', NULL),
    ('v1.09', 3895, 'CROSS', NULL),
    ('v1.09', 3896, 'CROSS', NULL),
    ('v1.09', 3897, 'CROSS', NULL),
    ('v1.09', 3898, 'CROSS', NULL),
    ('v1.09', 3899, 'CROSS', NULL),
    ('v1.09', 3900, 'CROSS', NULL),
    ('v1.09', 3901, 'CROSS', NULL),
    ('v1.09', 3902, 'CROSS', NULL),
    ('v1.09', 3903, 'CROSS', NULL),
    ('v1.09', 3904, 'CROSS', NULL),
    ('v1.09', 3905, 'CROSS', NULL),
    ('v1.09', 3906, 'CROSS', NULL),
    ('v1.09', 3907, 'CROSS', NULL),
    ('v1.09', 3908, 'INSERT', NULL),
    ('v1.09', 3909, 'CROSS', NULL),
    ('v1.09', 3910, 'CROSS', NULL),
    ('v1.09', 3911, 'CROSS', NULL),
    ('v1.09', 3912, 'CROSS', NULL),
    ('v1.09', 3913, 'CROSS', NULL),
    ('v1.09', 3914, 'CROSS', NULL),
    ('v1.09', 3915, 'CROSS', NULL),
    ('v1.09', 3916, 'CROSS', NULL),
    ('v1.09', 3918, 'CROSS', NULL),
    ('v1.09', 3919, 'CROSS', NULL),
    ('v1.09', 3920, 'CROSS', NULL),
    ('v1.09', 3921, 'CROSS', NULL),
    ('v1.09', 3922, 'CROSS', NULL),
    ('v1.09', 3923, 'CROSS', NULL),
    ('v1.09', 3924, 'CROSS', NULL),
    ('v1.09', 3925, 'CROSS', NULL),
    ('v1.09', 3926, 'CROSS', NULL),
    ('v1.09', 3927, 'CROSS', NULL),
    ('v1.09', 3928, 'CROSS', NULL),
    ('v1.09', 3929, 'CROSS', NULL),
    ('v1.09', 3930, 'CROSS', NULL),
    ('v1.09', 3931, 'INSERT', NULL),
    ('v1.09', 3932, 'CROSS', NULL),
    ('v1.09', 3933, 'CROSS', NULL),
    ('v1.09', 3934, 'CROSS', NULL),
    ('v1.09', 3935, 'CROSS', NULL),
    ('v1.09', 3936, 'CROSS', NULL),
    ('v1.09', 3937, 'CROSS', NULL),
    ('v1.09', 3938, 'CROSS', NULL),
    ('v1.09', 3939, 'CROSS', NULL),
    ('v1.09', 3940, 'CROSS', NULL),
    ('v1.09', 3941, 'CROSS', NULL),
    ('v1.09', 3942, 'CROSS', NULL),
    ('v1.09', 3943, 'CROSS', NULL),
    ('v1.09', 3944, 'CROSS', NULL),
    ('v1.09', 3945, 'CROSS', NULL),
    ('v1.09', 3946, 'CROSS', NULL),
    ('v1.09', 3947, 'CROSS', NULL),
    ('v1.09', 3948, 'CROSS', NULL),
    ('v1.09', 3949, 'CROSS', NULL),
    ('v1.09', 3950, 'CROSS', NULL),
    ('v1.09', 3951, 'CROSS', NULL),
    ('v1.09', 3952, 'CROSS', NULL),
    ('v1.09', 3953, 'CROSS', NULL),
    ('v1.09', 3954, 'CROSS', NULL),
    ('v1.09', 3955, 'CROSS', NULL),
    ('v1.09', 3956, 'CROSS', NULL),
    ('v1.09', 3957, 'CROSS', NULL),
    ('v1.09', 3958, 'CROSS', NULL),
    ('v1.09', 3959, 'CROSS', NULL),
    ('v1.09', 3960, 'CROSS', NULL),
    ('v1.09', 3961, 'CROSS', NULL),
    ('v1.09', 3962, 'CROSS', NULL),
    ('v1.09', 3963, 'CROSS', NULL),
    ('v1.09', 3964, 'CROSS', NULL),
    ('v1.09', 3965, 'CROSS', NULL),
    ('v1.09', 3966, 'CROSS', NULL),
    ('v1.09', 3967, 'CROSS', NULL),
    ('v1.09', 3968, 'CROSS', NULL),
    ('v1.09', 3969, 'INSERT', NULL),
    ('v1.09', 3970, 'INSERT', NULL), -- Both labels are recorded; no prior PRO 2 appearance is listed.
    ('v1.09', 3971, 'INSERT', NULL),
    ('v1.09', 3973, 'CROSS', NULL),
    ('v1.09', 3974, 'CROSS', NULL),
    ('v1.09', 3975, 'CROSS', NULL),
    ('v1.09', 3976, 'CROSS', NULL),
    ('v1.09', 3977, 'CROSS', NULL),
    ('v1.09', 3978, 'CROSS', NULL),
    ('v1.09', 3979, 'CROSS', NULL),
    ('v1.09', 3980, 'CROSS', NULL),
    ('v1.09', 3981, 'CROSS', NULL),
    ('v1.09', 3982, 'CROSS', NULL),
    ('v1.09', 3983, 'CROSS', NULL),
    ('v1.09', 3984, 'CROSS', NULL),
    ('v1.09', 3985, 'CROSS', NULL),
    ('v1.09', 3986, 'CROSS', NULL),
    ('v1.09', 3987, 'CROSS', NULL),
    ('v1.09', 3988, 'CROSS', NULL),
    ('v1.09', 3989, 'CROSS', NULL),
    ('v1.09', 3990, 'CROSS', NULL),
    ('v1.09', 3991, 'CROSS', NULL),
    ('v1.09', 3993, 'CROSS', NULL),
    ('v1.09', 3994, 'CROSS', NULL),
    ('v1.09', 3995, 'CROSS', NULL),
    ('v1.09', 3996, 'CROSS', NULL),
    ('v1.09', 3997, 'CROSS', NULL),
    ('v1.09', 3998, 'CROSS', NULL),
    ('v1.09', 3999, 'CROSS', NULL),
    ('v1.09', 4001, 'CROSS', NULL),
    ('v1.09', 4002, 'CROSS', NULL),
    ('v1.09', 4003, 'CROSS', NULL),
    ('v1.09', 4004, 'CROSS', NULL),
    ('v1.09', 4005, 'CROSS', NULL),
    ('v1.09', 4006, 'CROSS', NULL),
    ('v1.09', 4007, 'CROSS', NULL),
    ('v1.09', 4008, 'CROSS', NULL),
    ('v1.09', 4009, 'CROSS', NULL),
    ('v1.09', 4010, 'CROSS', NULL),
    ('v1.09', 4011, 'CROSS', NULL),
    ('v1.09', 4012, 'CROSS', NULL),
    ('v1.09', 4013, 'CROSS', NULL),
    ('v1.09', 4014, 'CROSS', NULL),
    ('v1.09', 4015, 'CROSS', NULL),
    ('v1.09', 4016, 'CROSS', NULL),
    ('v1.09', 4017, 'INSERT', NULL),
    ('v1.09', 4018, 'CROSS', NULL),
    ('v1.09', 4019, 'CROSS', NULL),
    ('v1.09', 4020, 'CROSS', NULL),
    ('v1.09', 4021, 'CROSS', NULL),
    ('v1.09', 4022, 'CROSS', NULL),
    ('v1.09', 4023, 'CROSS', NULL),
    ('v1.09', 4024, 'CROSS', NULL),
    ('v1.09', 4025, 'CROSS', NULL),
    ('v1.09', 4026, 'CROSS', NULL),
    ('v1.09', 4027, 'CROSS', NULL),
    ('v1.09', 4028, 'CROSS', NULL),
    ('v1.09', 4029, 'CROSS', NULL),
    ('v1.09', 4030, 'CROSS', NULL),
    ('v1.09', 4031, 'CROSS', NULL),
    ('v1.09', 4032, 'CROSS', NULL),
    ('v1.09', 4033, 'CROSS', NULL),
    ('v1.09', 4034, 'CROSS', NULL),
    ('v1.09', 4035, 'CROSS', NULL),
    ('v1.09', 4036, 'CROSS', NULL),
    ('v1.09', 4037, 'CROSS', NULL),
    ('v1.09', 4038, 'CROSS', NULL),
    ('v1.09', 4039, 'CROSS', NULL),
    ('v1.09', 4040, 'CROSS', NULL),
    ('v1.09', 4041, 'CROSS', NULL),
    ('v1.09', 4042, 'CROSS', NULL),
    ('v1.09', 4043, 'CROSS', NULL),
    ('v1.09', 4044, 'CROSS', NULL),
    ('v1.09', 4045, 'CROSS', NULL),
    ('v1.09', 4046, 'CROSS', NULL),
    ('v1.09', 4047, 'CROSS', NULL),
    ('v1.09', 4048, 'CROSS', NULL),
    ('v1.09', 4049, 'CROSS', NULL),
    ('v1.09', 4050, 'CROSS', NULL),
    ('v1.09', 4051, 'CROSS', NULL),
    ('v1.09', 4052, 'CROSS', NULL),
    ('v1.09', 4053, 'CROSS', NULL),
    ('v1.09', 4054, 'CROSS', NULL),
    ('v1.09', 4055, 'CROSS', NULL),
    ('v1.09', 4056, 'CROSS', NULL),
    ('v1.09', 4057, 'CROSS', NULL),
    ('v1.09', 4058, 'CROSS', NULL),
    ('v1.09', 4059, 'INSERT', NULL),
    ('v1.09', 4060, 'CROSS', NULL),
    ('v1.09', 4061, 'CROSS', NULL),
    ('v1.09', 4062, 'CROSS', NULL),
    ('v1.09', 4063, 'CROSS', NULL),
    ('v1.09', 4064, 'CROSS', NULL),
    ('v1.09', 4065, 'CROSS', NULL),
    ('v1.09', 4066, 'CROSS', NULL),
    ('v1.09', 4067, 'CROSS', NULL),
    ('v1.09', 4068, 'CROSS', NULL),
    ('v1.09', 4069, 'CROSS', NULL),
    ('v1.09', 4070, 'CROSS', NULL),
    ('v1.09', 4071, 'CROSS', NULL),
    ('v1.09', 4072, 'CROSS', NULL),
    ('v1.09', 4073, 'CROSS', NULL),
    ('v1.09', 4074, 'CROSS', NULL),
    ('v1.09', 4075, 'CROSS', NULL),
    ('v1.09', 4076, 'CROSS', NULL),
    ('v1.09', 4077, 'CROSS', NULL),
    ('v1.09', 4078, 'CROSS', NULL),
    ('v1.09', 4079, 'CROSS', NULL),
    ('v1.09', 4080, 'CROSS', NULL),
    ('v1.09', 4081, 'CROSS', NULL),
    ('v1.09', 4082, 'CROSS', NULL),
    ('v1.09', 4083, 'CROSS', NULL),
    ('v1.09', 4084, 'CROSS', NULL),
    ('v1.09', 4085, 'CROSS', NULL),
    ('v1.09', 4086, 'CROSS', NULL),
    ('v1.09', 4087, 'CROSS', NULL),
    ('v1.09', 4096, 'INSERT', NULL),
    ('v1.09', 4097, 'INSERT', NULL),
    ('v1.09', 4098, 'INSERT', NULL),
    ('v1.09', 4099, 'INSERT', NULL),
    ('v1.09', 4100, 'INSERT', NULL),
    ('v1.09', 4101, 'INSERT', NULL),
    ('v1.09', 4102, 'INSERT', NULL),
    ('v1.09', 4103, 'INSERT', NULL),
    ('v1.09', 4104, 'INSERT', 'MASTERS OF INFINITY'),
    ('v1.09', 4125, 'INSERT', NULL),
    ('v1.09', 4127, 'INSERT', NULL),
    ('v1.09', 4129, 'INSERT', NULL),
    ('v1.09', 4131, 'INSERT', NULL),
    ('v1.09', 4153, 'EXISTS', NULL),
    ('v1.09', 4155, 'INSERT', NULL), -- Listed under New Charts by Team Infinity.
    ('v1.09', 4169, 'INSERT', NULL),
    ('v1.09', 4172, 'EXISTS', NULL),
    ('v1.09', 4176, 'EXISTS', NULL),
    ('v1.09', 4177, 'EXISTS', NULL),
    ('v1.09', 4178, 'EXISTS', NULL),
    ('v1.09', 4179, 'EXISTS', NULL),
    ('v1.09', 4180, 'EXISTS', NULL),
    ('v1.09', 4181, 'EXISTS', NULL),
    ('v1.09', 4182, 'EXISTS', NULL),
    ('v1.09', 4188, 'EXISTS', NULL),
    ('v1.09', 4195, 'EXISTS', NULL),
    ('v1.09', 4197, 'INSERT', NULL),
    ('v1.09', 4198, 'INSERT', NULL),
    ('v1.09', 4199, 'INSERT', NULL),
    ('v1.09', 4200, 'INSERT', NULL),
    ('v1.09', 4201, 'INSERT', NULL),
    ('v1.09', 4202, 'INSERT', NULL),
    ('v1.09', 4203, 'INSERT', NULL),
    ('v1.09', 4204, 'INSERT', NULL),
    ('v1.09', 4205, 'INSERT', NULL),
    ('v1.09', 4206, 'INSERT', 'TRIO OV POWER'),
    ('v1.09', 4217, 'INSERT', NULL),
    ('v1.09', 4224, 'INSERT', NULL), -- Listed under New Charts by Team Infinity.
    ('v1.09', 4228, 'INSERT', NULL),
    ('v1.09', 4231, 'CROSS', 'Hidden chart in NX1 only accessible through a glitch.'),
    ('v1.09', 4232, 'INSERT', NULL),
    ('v1.09', 4233, 'EXISTS', NULL),
    ('v1.09', 4234, 'EXISTS', NULL),
    ('v1.09', 4235, 'EXISTS', NULL),
    ('v1.09', 4237, 'CROSS', NULL),
    ('v1.09', 4238, 'INSERT', NULL),
    ('v1.09', 4239, 'CROSS', NULL),
    ('v1.09', 4240, 'CROSS', NULL),
    ('v1.09', 4241, 'CROSS', NULL),
    ('v1.09', 4243, 'CROSS', NULL),
    ('v1.09', 4244, 'INSERT', NULL),
    ('v1.09', 4245, 'EXISTS', NULL),
    ('v1.09', 4246, 'INSERT', NULL),
    ('v1.09', 4247, 'INSERT', NULL),
    ('v1.09', 4248, 'INSERT', NULL),
    ('v1.09', 4249, 'INSERT', NULL),
    ('v1.09', 4250, 'INSERT', NULL),
    ('v1.09', 4251, 'INSERT', NULL),
    ('v1.09', 4252, 'INSERT', NULL),
    ('v1.09', 4253, 'INSERT', NULL),
    ('v1.09', 4254, 'INSERT', NULL),
    ('v1.09', 4255, 'EXISTS', NULL),
    ('v1.09', 4256, 'INSERT', NULL),
    ('v1.09', 4257, 'CROSS', NULL),
    ('v1.09', 4258, 'CROSS', NULL),
    ('v1.09', 4261, 'CROSS', NULL),
    ('v1.09', 4262, 'CROSS', NULL),
    ('v1.09', 4263, 'CROSS', NULL),
    ('v1.09', 4264, 'CROSS', NULL),
    ('v1.09', 4265, 'CROSS', NULL),
    ('v1.09', 4266, 'CROSS', NULL),
    ('v1.09', 4267, 'INSERT', NULL),
    ('v1.09', 4268, 'EXISTS', NULL),
    ('v1.09', 4269, 'INSERT', NULL),
    ('v1.09', 4270, 'INSERT', NULL),
    ('v1.09', 4273, 'CROSS', NULL),
    ('v1.09', 4274, 'CROSS', NULL),
    ('v1.09', 4275, 'INSERT', NULL),
    ('v1.09', 4276, 'INSERT', NULL),
    ('v1.09', 4277, 'INSERT', NULL),
    ('v1.09', 4278, 'EXISTS', NULL),
    ('v1.09', 4279, 'INSERT', NULL), -- First modeled appearance; earlier footage: https://youtu.be/kradYDQi5f8?t=1
    ('v1.09', 4280, 'EXISTS', NULL),
    ('v1.09', 4281, 'EXISTS', NULL),
    ('v1.09', 4282, 'CROSS', NULL),
    ('v1.09', 4283, 'CROSS', NULL),
    ('v1.09', 4284, 'CROSS', NULL),
    ('v1.09', 4285, 'CROSS', NULL),
    ('v1.09', 4286, 'CROSS', NULL),
    ('v1.09', 4295, 'INSERT', NULL),
    ('v1.09', 4296, 'INSERT', NULL),
    ('v1.09', 4297, 'EXISTS', NULL),
    ('v1.09', 4298, 'EXISTS', NULL),
    ('v1.09', 4299, 'EXISTS', NULL),
    ('v1.09', 4300, 'CROSS', NULL),
    ('v1.09', 4301, 'CROSS', NULL),
    ('v1.09', 4302, 'CROSS', NULL),
    ('v1.09', 4303, 'CROSS', NULL),
    ('v1.09', 4304, 'CROSS', NULL),
    ('v1.09', 4305, 'INSERT', NULL),
    ('v1.09', 4306, 'INSERT', NULL),
    ('v1.09', 4307, 'EXISTS', NULL),
    ('v1.09', 4308, 'EXISTS', NULL),
    ('v1.09', 4309, 'INSERT', NULL),
    ('v1.09', 4310, 'INSERT', NULL),
    ('v1.09', 4311, 'INSERT', NULL),
    ('v1.09', 4312, 'INSERT', NULL),
    ('v1.09', 4313, 'EXISTS', NULL),
    ('v1.09', 4314, 'EXISTS', NULL),
    ('v1.09', 4315, 'INSERT', NULL),
    ('v1.09', 4316, 'INSERT', NULL),
    ('v1.09', 4317, 'INSERT', NULL),
    ('v1.09', 4318, 'INSERT', NULL),
    ('v1.09', 4319, 'INSERT', NULL),
    ('v1.09', 4323, 'INSERT', NULL),
    ('v1.09', 4324, 'INSERT', NULL),
    ('v1.09', 4325, 'CROSS', NULL),
    ('v1.09', 4326, 'INSERT', NULL),
    ('v1.09', 4327, 'INSERT', NULL),
    ('v1.09', 4328, 'INSERT', NULL),
    ('v1.09', 4329, 'INSERT', NULL),
    ('v1.09', 4330, 'INSERT', NULL),
    ('v1.09', 4331, 'INSERT', NULL),
    ('v1.09', 4332, 'INSERT', NULL),
    ('v1.09', 4333, 'INSERT', NULL),
    -- Four PRO 2 routines were removed in v1.03 and are visible again by
    -- v1.09, despite the legacy v1.10 dates. The exact return date is unknown.
    ('v1.09', 3636, 'REVIVE', NULL), -- https://youtu.be/DUmMP57QriU?t=1422
    ('v1.09', 3693, 'REVIVE', NULL), -- https://youtu.be/DUmMP57QriU?t=1486
    ('v1.09', 3702, 'REVIVE', NULL), -- https://youtu.be/DUmMP57QriU?t=1503
    ('v1.09', 3724, 'REVIVE', NULL), -- https://youtu.be/DUmMP57QriU?t=1522
    -- Both hidden NX2 patterns enter this branch for the first time here.
    -- https://pumpout.anyhowstep.com/charts/6498 https://pumpout.anyhowstep.com/charts/6499
    ('v1.10', 6498, 'CROSS', NULL),
    ('v1.10', 6499, 'CROSS', NULL);

-- Anubis and Kill Them! Short Cut are seen in the final arcade menu,
-- without evidence of a new debut or explicit revival in this patch.
-- https://youtu.be/GEkpgQFkJPo?t=530 and https://youtu.be/GEkpgQFkJPo?t=1470
INSERT INTO _inf_chart_events VALUES
    ('v1.10', 3599, 'EXISTS', NULL),
    ('v1.10', 3600, 'EXISTS', NULL),
    ('v1.10', 3601, 'EXISTS', NULL),
    ('v1.10', 3602, 'EXISTS', NULL),
    ('v1.10', 3603, 'EXISTS', NULL),
    ('v1.10', 3604, 'EXISTS', NULL),
    ('v1.10', 3605, 'EXISTS', NULL),
    ('v1.10', 3606, 'EXISTS', NULL),
    ('v1.10', 4334, 'EXISTS', NULL),
    ('v1.10', 4335, 'EXISTS', NULL);

-- The v1.07 Team changelog calls this D??. Both recordings show the
-- same score breakdown and the same chart; the later log calls it DP??.
-- https://youtu.be/jipzZvuWV14?t=1
-- https://youtu.be/6U9P6ftFNwI?t=4
INSERT INTO _inf_chart_events VALUES ('v1.07', 3130, 'INSERT', NULL);
UPDATE _inf_chart_events SET operationTitle = 'EXISTS'
WHERE patch = 'v1.09' AND sourceKey = 3130;

-- Individual charts matched to the visible v1.10 Chart Select rosters.
-- https://youtu.be/GEkpgQFkJPo?t=533 (Clockwork Genesis through Feels Just Like That Night)
-- These are observations, not debuts. Do not copy the rest of the aggregate.
CREATE TEMP TABLE _inf_v110_menu(
    sourceKey INTEGER PRIMARY KEY, songId INTEGER NOT NULL,
    modeTitle TEXT NOT NULL, level TEXT NOT NULL,
    slotLabel TEXT, sourceLabel TEXT
);
INSERT INTO _inf_v110_menu VALUES
    (3607, 540, 'Single',             '02', 'EASY',        'PRO'),
    (3608, 540, 'Single',             '08', 'NORMAL',      'PRO'),
    (3609, 540, 'Single',             '12', 'HARD',        'PRO'),
    (3610, 540, 'Single',             '15', 'CRAZY',       'PRO'),
    (3611, 540, 'Double',             '05', 'FREESTYLE',   'PRO'),
    (3612, 540, 'Double',             '18', 'NIGHTMARE',   'PRO'),
    (3613, 540, 'Half-Double',        '11', 'HALF-DOUBLE', 'PRO'),
    (3615, 541, 'Single',             '02', 'EASY',        'PRO'),
    (3616, 541, 'Single',             '03', 'NORMAL',      'PRO'),
    (3617, 541, 'Single',             '08', 'HARD',        'PRO'),
    (3618, 541, 'Single',             '12', 'CRAZY',       'PRO'),
    (3619, 541, 'Double',             '09', 'FREESTYLE',   'PRO'),
    (3620, 541, 'Double',             '12', 'NIGHTMARE',   'PRO'),
    (3621, 541, 'Half-Double',        '14', 'HALF-DOUBLE', 'PRO'),
    ( 783, 127, 'Single',             '04', NULL,          'FIESTA EX'),
    ( 784, 127, 'Single',             '05', 'HARD',        NULL),
    ( 785, 127, 'Single',             '10', 'CRAZY',       NULL),
    ( 786, 127, 'Single',             '14', 'CRAZY',       'ANOTHER'),
    ( 787, 127, 'Double',             '15', 'NIGHTMARE',   NULL),
    ( 788, 127, 'Double',             '18', 'NIGHTMARE',   'ANOTHER'),
    ( 789, 127, 'Single Performance', '01', 'NORMAL',      NULL),
    ( 790, 127, 'Double Performance', '06', 'FREESTYLE',   NULL),
    (3623, 127, 'Single',             '03', 'NORMAL',      'PRO'),
    (3624, 127, 'Single',             '07', 'HARD',        'PRO'),
    (3625, 127, 'Single',             '09', 'CRAZY',       'PRO'),
    (3626, 127, 'Double',             '08', 'FREESTYLE',   'PRO'),
    (3627, 127, 'Double',             '13', 'NIGHTMARE',   'PRO'),
    (3628, 127, 'Half-Double',        '07', 'HALF-DOUBLE', 'PRO'),
    (3629, 542, 'Single',             '02', 'EASY',        'PRO'),
    (3630, 542, 'Single',             '05', 'NORMAL',      'PRO'),
    (3631, 542, 'Single',             '11', 'HARD',        'PRO'),
    (3632, 542, 'Single',             '14', 'CRAZY',       'PRO'),
    (3633, 542, 'Double',             '11', 'FREESTYLE',   'PRO'),
    (3634, 542, 'Double',             '17', 'NIGHTMARE',   'PRO'),
    (3635, 542, 'Half-Double',        '10', 'HALF-DOUBLE', 'PRO'),
    ( 791, 128, 'Single Performance', '02', 'NORMAL',      NULL),
    ( 792, 128, 'Double',             '11', 'FREESTYLE',   NULL),
    ( 793, 128, 'Double',             '17', 'NIGHTMARE',   NULL),
    ( 794, 128, 'Single',             '04', NULL,          'FIESTA EX'),
    ( 795, 128, 'Single',             '07', NULL,          'FIESTA EX'),
    ( 796, 128, 'Single',             '09', 'HARD',        NULL),
    ( 797, 128, 'Single',             '16', 'CRAZY',       NULL),
    (3638, 128, 'Single',             '05', 'NORMAL',      'PRO'),
    (3639, 128, 'Single',             '12', 'HARD',        'PRO'),
    (3640, 128, 'Single',             '15', 'CRAZY',       'PRO'),
    (3641, 128, 'Double',             '13', 'FREESTYLE',   'PRO'),
    (3643, 128, 'Half-Double',        '16', 'HALF-DOUBLE', 'PRO'),
    (3644, 543, 'Single',             '02', 'EASY',        'PRO'),
    (3645, 543, 'Single',             '05', 'NORMAL',      'PRO'),
    (3646, 543, 'Single',             '10', 'HARD',        'PRO'),
    (3647, 543, 'Single',             '16', 'CRAZY',       'PRO'),
    (3648, 543, 'Double',             '10', 'FREESTYLE',   'PRO'),
    (3649, 543, 'Double',             '16', 'NIGHTMARE',   'PRO'),
    (3650, 543, 'Half-Double',        '09', 'HALF-DOUBLE', 'PRO'),
    (3653, 544, 'Single',             '02', 'EASY',        NULL),
    (3654, 544, 'Single',             '05', 'NORMAL',      NULL),
    (3655, 544, 'Single',             '07', 'HARD',        'PRO'),
    (3656, 544, 'Single',             '11', 'CRAZY',       'PRO'),
    (3657, 544, 'Double',             '08', 'FREESTYLE',   'PRO'),
    (3658, 544, 'Double',             '13', 'NIGHTMARE',   'PRO'),
    (3659, 544, 'Half-Double',        '08', 'HALF-DOUBLE', 'PRO'),
    (3660, 544, 'Double',             '17', NULL,          'INFINITY');

INSERT INTO _inf_chart_events
SELECT 'v1.10', x.sourceKey, 'EXISTS', NULL
FROM _inf_v110_menu x JOIN chart c ON c.chartId = x.sourceKey AND c.songId = x.songId;

-- Chart-level Appearance and Label Logs in v1.09, not removals of the
-- charts themselves. The audited label events for #3117 and #3577 are
-- allocated with the other new functional labels below.
CREATE TEMP TABLE _inf_open_v109(sourceKey INTEGER PRIMARY KEY, unlockRemoved INTEGER, description TEXT);
INSERT INTO _inf_open_v109 VALUES
    (1272, 1, 'Available for normal play. Has different gimmicks from the Fiesta 2 version.'),
    (1276, 1, NULL),
    (1286, 1, NULL),
    (2979, 1, NULL),
    (2984, 1, NULL),
    (3006, 1, NULL),
    (3017, 1, NULL),
    (3039, 1, NULL),
    (3054, 1, NULL),
    (3065, 1, NULL),
    (3087, 1, NULL),
    (3108, 1, NULL),
    (3117, 0, NULL),
    (3577, 0, NULL),
    (3614, 1, NULL),
    (3685, 1, NULL),
    (3725, 1, NULL),
    (3892, 1, NULL),
    (4153, 1, NULL),
    (4172, 1, NULL),
    (4176, 1, NULL),
    (4177, 1, NULL),
    (4178, 1, NULL),
    (4179, 1, NULL),
    (4180, 1, NULL),
    (4181, 1, NULL),
    (4182, 1, NULL),
    (4188, 1, NULL),
    (4195, 1, NULL),
    (4268, 1, NULL);

UPDATE _inf_chart_events AS e SET description = coalesce(x.description, 'Available for normal play')
FROM _inf_open_v109 x WHERE e.patch = 'v1.09' AND e.sourceKey = x.sourceKey;

CREATE TEMP TABLE _inf_levels(patch TEXT, sourceKey INTEGER, modeTitle TEXT, level TEXT, PRIMARY KEY (patch, sourceKey));
-- The five Miss S' Story patterns match the Encore note grids. No addition
-- is documented within Infinity; use the nearest observed Infinity levels
-- at the model boundary, not the separately observed Encore meters.
INSERT INTO _inf_levels VALUES
    ('v1.03', 2504, 'Single', '05'),
    ('v1.03', 2506, 'Single Performance', '03'),
    ('v1.03', 2507, 'Double Performance', '05'),
    ('v1.03', 3204, 'Half-Double', '03'),
    ('v1.03', 3205, 'Single', '12');
INSERT INTO _inf_levels
SELECT 'v1.03', sourceKey, modeTitle, level FROM _inf_v103_cut_slots;

-- First known Infinity ratings for the inherited slots above. These are
-- baseline values, not claims of independently observed early rerates.
WITH baseline(patch, ratings) AS (
    VALUES
      ('v1.03', '[
        [115,"Double","06"],[116,"Double","14"],[117,"Single","02"],[118,"Single","04"],[119,"Single","05"],[120,"Single","07"],[121,"Single","10"],
        [122,"Single","13"],[123,"Single","04"],[124,"Single","05"],[125,"Single","10"],[126,"Double","05"],[127,"Double","13"],[128,"Single Performance","02"],
        [129,"Double Performance","04"],[130,"Double","06"],[131,"Double","13"],[132,"Single","02"],[133,"Single","04"],[134,"Single","05"],[135,"Single","12"],
        [726,"Double","14"],[727,"Double","21"],[728,"Single","04"],[729,"Single","14"],[730,"Single","21"],[731,"Single","17"],[732,"Double","19"],
        [733,"Double Performance","06"],[828,"Double Performance","05"],[829,"Double","13"],[830,"Double","20"],[831,"Single","04"],[832,"Single","07"],[833,"Single","11"],
        [834,"Single","16"],[835,"Single","18"],[836,"Single","19"],[999,"Double","12"],[1000,"Double","19"],[1001,"Single","11"],[1002,"Single","18"],
        [1003,"Single Performance","02"],[1004,"Double Performance","03"],[1014,"Routine","13"],[1015,"Double","13"],[1016,"Double","19"],[1017,"Double","22"],[1018,"Double","23"],
        [1019,"Single","04"],[1020,"Single","07"],[1021,"Single","11"],[1022,"Single","17"],[1023,"Single","20"],[1110,"Single","08"],[1111,"Single","16"],
        [1112,"Double","10"],[1113,"Double","15"],[2098,"Single","03"],[2099,"Single","07"],[2100,"Single","10"],[2101,"Single","16"],[2102,"Double","05"],
        [2103,"Double","13"],[2104,"Double","15"],[2105,"Single Performance","04"],[2106,"Double Performance","05"],[2129,"Single","04"],[2130,"Single","07"],[2131,"Single","11"],
        [2132,"Single","15"],[2133,"Double","05"],[2134,"Double","13"],[2135,"Double","16"],[2136,"Double","21"],[2137,"Single Performance","03"],[2138,"Double Performance","04"],
        [2205,"Single","03"],[2206,"Single","05"],[2207,"Single","15"],[2208,"Single","16"],[2209,"Single","08"],[2210,"Double","14"],[2211,"Double","11"],
        [2212,"Double","04"],[2213,"Single Performance","03"],[2214,"Double Performance","04"],[2361,"Single","18"],[2362,"Single","13"],[2363,"Single","09"],[2364,"Single","03"],
        [2365,"Double","13"],[2366,"Double","10"],[2367,"Double","19"],[2446,"Single","05"],[2447,"Single","15"],[2448,"Double","19"],[2449,"Single Performance","03"],
        [2450,"Double Performance","06"],[3129,"Single","06"],[4271,"Single","16"],[4320,"Single","08"],[4321,"Single","19"],[4322,"Double","22"],
        [4336,"Single","13"],[4337,"Single","18"],[4338,"Single","21"]
      ]'),
      ('v1.05', '[
        [819,"Single","02"],[820,"Single","07"],[821,"Single","08"],[822,"Single","17"],[823,"Single","18"],[824,"Single","19"],
        [825,"Double","18"],[826,"Single Performance","02"],[827,"Double Performance","04"]
      ]')
)
INSERT INTO _inf_levels
SELECT patch, j.value ->> 0, j.value ->> 1, j.value ->> 2
FROM baseline CROSS JOIN json_each(ratings) j;

INSERT INTO _inf_levels VALUES
    ('v1.03', 734, 'Double', '05'),
    ('v1.03', 735, 'Single', '02'),
    ('v1.03', 736, 'Double', '17'),
    ('v1.03', 737, 'Single', '06'),
    ('v1.03', 738, 'Single', '15'),
    ('v1.03', 783, 'Single', '04'),
    ('v1.03', 784, 'Single', '05'),
    ('v1.03', 785, 'Single', '10'),
    ('v1.03', 786, 'Single', '14'),
    ('v1.03', 787, 'Double', '15'),
    ('v1.03', 788, 'Double', '18'),
    ('v1.03', 789, 'Single', '01'),
    ('v1.03', 790, 'Double', '06'),
    ('v1.03', 791, 'Single', '02'),
    ('v1.03', 792, 'Double', '11'),
    ('v1.03', 793, 'Double', '17'),
    ('v1.03', 794, 'Single', '04'),
    ('v1.03', 795, 'Single', '07'),
    ('v1.03', 796, 'Single', '09'),
    ('v1.03', 797, 'Single', '16'),
    ('v1.03', 972, 'Single', '15'),
    ('v1.03', 973, 'Single', '21'),
    ('v1.03', 1237, 'Double', '16'),
    ('v1.03', 1247, 'Single', '05'),
    ('v1.03', 1248, 'Single', '09'),
    ('v1.03', 1249, 'Single', '17'),
    ('v1.03', 1250, 'Double', '11'),
    ('v1.03', 1251, 'Double', '18'),
    ('v1.03', 1256, 'Single', '04'),
    ('v1.03', 1257, 'Single', '07'),
    ('v1.03', 1258, 'Single', '10'),
    ('v1.03', 1259, 'Single', '17'),
    ('v1.03', 1260, 'Single', '19'),
    ('v1.03', 1264, 'Double', '15'),
    ('v1.03', 1265, 'Double', '18'),
    ('v1.03', 1268, 'Double', '26'),
    ('v1.03', 1272, 'Single', '23'),
    ('v1.03', 1273, 'Single', '06'),
    ('v1.03', 1274, 'Single', '12'),
    ('v1.03', 1276, 'Single', '18'),
    ('v1.03', 1278, 'Half-Double', '08'),
    ('v1.03', 1283, 'Single', '08'),
    ('v1.03', 1284, 'Single', '12'),
    ('v1.03', 1285, 'Single', '17'),
    ('v1.03', 1286, 'Single', '20'),
    ('v1.03', 1288, 'Half-Double', '15'),
    ('v1.03', 1543, 'Single', '03'),
    ('v1.03', 1544, 'Single', '05'),
    ('v1.03', 1545, 'Single', '09'),
    ('v1.03', 1610, 'Single', '02'),
    ('v1.03', 1611, 'Single', '07'),
    ('v1.03', 1612, 'Single', '09'),
    ('v1.03', 2978, 'Routine', '10'),
    ('v1.03', 2979, 'Double', '19'),
    ('v1.03', 2980, 'Double', '16'),
    ('v1.03', 2982, 'Double', '09'),
    ('v1.03', 2984, 'Single', '19'),
    ('v1.03', 2985, 'Single', '15'),
    ('v1.03', 2986, 'Single', '02'),
    ('v1.03', 2987, 'Single', '04'),
    ('v1.03', 2989, 'Single', '11'),
    ('v1.03', 2990, 'Single', '08'),
    ('v1.03', 2991, 'Single', '03'),
    ('v1.03', 2992, 'Single', '07'),
    ('v1.03', 2993, 'Single', '12'),
    ('v1.03', 2994, 'Single', '14'),
    ('v1.03', 2995, 'Single', '17'),
    ('v1.03', 2996, 'Double', '05'),
    ('v1.03', 2997, 'Double', '11'),
    ('v1.03', 2998, 'Double', '16'),
    ('v1.03', 3001, 'Double', '16'),
    ('v1.03', 3002, 'Double', '13'),
    ('v1.03', 3004, 'Double', '05'),
    ('v1.03', 3006, 'Single', '21'),
    ('v1.03', 3007, 'Single', '18'),
    ('v1.03', 3008, 'Single', '15'),
    ('v1.03', 3009, 'Single', '12'),
    ('v1.03', 3010, 'Single', '09'),
    ('v1.03', 3011, 'Single', '04'),
    ('v1.03', 3013, 'Single', '01'),
    ('v1.03', 3014, 'Single', '03'),
    ('v1.03', 3015, 'Single', '06'),
    ('v1.03', 3016, 'Single', '11'),
    ('v1.03', 3017, 'Single', '16'),
    ('v1.03', 3018, 'Double', '03'),
    ('v1.03', 3019, 'Double', '10'),
    ('v1.03', 3020, 'Double', '16'),
    ('v1.03', 3021, 'Routine', '09'),
    ('v1.03', 3022, 'Routine', '16'),
    ('v1.03', 3023, 'Double', '18'),
    ('v1.03', 3024, 'Double', '13'),
    ('v1.03', 3025, 'Double', '09'),
    ('v1.03', 3027, 'Half-Double', '14'),
    ('v1.03', 3028, 'Single', '19'),
    ('v1.03', 3029, 'Single', '17'),
    ('v1.03', 3030, 'Single', '14'),
    ('v1.03', 3031, 'Single', '10'),
    ('v1.03', 3032, 'Single', '07'),
    ('v1.03', 3033, 'Single', '03'),
    ('v1.03', 3034, 'Single', '02'),
    ('v1.03', 3035, 'Single', '04'),
    ('v1.03', 3037, 'Single', '08'),
    ('v1.03', 3038, 'Single', '11'),
    ('v1.03', 3039, 'Single', '15'),
    ('v1.03', 3040, 'Double', '04'),
    ('v1.03', 3041, 'Double', '07'),
    ('v1.03', 3043, 'Routine', '15'),
    ('v1.03', 3045, 'Double', '21'),
    ('v1.03', 3049, 'Single', '04'),
    ('v1.03', 3051, 'Single', '08'),
    ('v1.03', 3052, 'Single', '12'),
    ('v1.03', 3053, 'Single', '16'),
    ('v1.03', 3054, 'Single', '22'),
    ('v1.03', 3056, 'Double', '13'),
    ('v1.03', 3057, 'Double', '18'),
    ('v1.03', 3059, 'Routine', '06'),
    ('v1.03', 3060, 'Single', '05'),
    ('v1.03', 3061, 'Single', '08'),
    ('v1.03', 3062, 'Single', '12'),
    ('v1.03', 3063, 'Single', '17'),
    ('v1.03', 3064, 'Single', '20'),
    ('v1.03', 3065, 'Single', '21'),
    ('v1.03', 3067, 'Double', '14'),
    ('v1.03', 3068, 'Double', '18'),
    ('v1.03', 3069, 'Double', '21'),
    ('v1.03', 3070, 'Single', '03'),
    ('v1.03', 3072, 'Single', '09'),
    ('v1.03', 3073, 'Single', '14'),
    ('v1.03', 3074, 'Single', '17'),
    ('v1.03', 3076, 'Double', '09'),
    ('v1.03', 3077, 'Double', '15'),
    ('v1.03', 3078, 'Double', '21'),
    ('v1.03', 3080, 'Single', '01'),
    ('v1.03', 3081, 'Single', '03'),
    ('v1.03', 3082, 'Single', '09'),
    ('v1.03', 3083, 'Single', '14'),
    ('v1.03', 3084, 'Double', '03'),
    ('v1.03', 3085, 'Double', '06'),
    ('v1.03', 3086, 'Double', '13'),
    ('v1.03', 3087, 'Double', '16'),
    ('v1.03', 3090, 'Double', '19'),
    ('v1.03', 3091, 'Double', '13'),
    ('v1.03', 3094, 'Single', '16'),
    ('v1.03', 3097, 'Single', '12'),
    ('v1.03', 3098, 'Single', '16'),
    ('v1.03', 3099, 'Single', '20'),
    ('v1.03', 3104, 'Single', '02'),
    ('v1.03', 3105, 'Single', '04'),
    ('v1.03', 3106, 'Single', '07'),
    ('v1.03', 3107, 'Single', '13'),
    ('v1.03', 3108, 'Single', '19'),
    ('v1.03', 3109, 'Double', '03'),
    ('v1.03', 3110, 'Double', '10'),
    ('v1.03', 3112, 'Double', '18'),
    ('v1.03', 3114, 'Double', '14'),
    ('v1.03', 3115, 'Double', '08'),
    ('v1.03', 3116, 'Half-Double', '04'),
    ('v1.03', 3117, 'Single', '17'),
    ('v1.03', 3118, 'Single', '12'),
    ('v1.03', 3119, 'Single', '09'),
    ('v1.03', 3120, 'Single', '05'),
    ('v1.03', 3121, 'Single', '02'),
    ('v1.03', 3577, 'Single', '01'),
    ('v1.03', 3599, 'Single', '01'),
    ('v1.03', 3600, 'Single', '03'),
    ('v1.03', 3601, 'Single', '07'),
    ('v1.03', 3602, 'Single', '14'),
    ('v1.03', 3603, 'Double', '06'),
    ('v1.03', 3604, 'Double', '14'),
    ('v1.03', 3605, 'Half-Double', '11'),
    ('v1.03', 3607, 'Single', '02'),
    ('v1.03', 3608, 'Single', '08'),
    ('v1.03', 3609, 'Single', '12'),
    ('v1.03', 3610, 'Single', '15'),
    ('v1.03', 3611, 'Double', '05'),
    ('v1.03', 3612, 'Double', '18'),
    -- Use the first known Infinity HDB19 as its Infinity baseline, not
    -- as the PRO rating of the same Xuxa pattern.
    ('v1.03', 3773, 'Half-Double', '19'),
    ('v1.03', 3613, 'Half-Double', '11'),
    ('v1.03', 3614, 'Single', '21'),
    ('v1.03', 3615, 'Single', '02'),
    ('v1.03', 3616, 'Single', '03'),
    ('v1.03', 3617, 'Single', '08'),
    ('v1.03', 3618, 'Single', '12'),
    ('v1.03', 3619, 'Double', '09'),
    ('v1.03', 3620, 'Double', '12'),
    ('v1.03', 3621, 'Half-Double', '14'),
    ('v1.03', 3624, 'Single', '07'),
    ('v1.03', 3625, 'Single', '09'),
    ('v1.03', 3626, 'Double', '08'),
    ('v1.03', 3627, 'Double', '13'),
    ('v1.03', 3628, 'Half-Double', '07'),
    ('v1.03', 3629, 'Single', '02'),
    ('v1.03', 3630, 'Single', '05'),
    ('v1.03', 3631, 'Single', '11'),
    ('v1.03', 3632, 'Single', '14'),
    ('v1.03', 3633, 'Double', '11'),
    ('v1.03', 3634, 'Double', '17'),
    ('v1.03', 3635, 'Half-Double', '10'),
    ('v1.03', 3637, 'Single', '02'),
    ('v1.03', 3638, 'Single', '05'),
    ('v1.03', 3639, 'Single', '12'),
    ('v1.03', 3640, 'Single', '15'),
    ('v1.03', 3641, 'Double', '13'),
    ('v1.03', 3642, 'Double', '19'),
    ('v1.03', 3643, 'Half-Double', '16'),
    ('v1.03', 3644, 'Single', '02'),
    ('v1.03', 3645, 'Single', '05'),
    ('v1.03', 3646, 'Single', '10'),
    ('v1.03', 3647, 'Single', '16'),
    ('v1.03', 3648, 'Double', '10'),
    ('v1.03', 3649, 'Double', '16'),
    ('v1.03', 3650, 'Half-Double', '09'),
    ('v1.03', 3653, 'Single', '02'),
    ('v1.03', 3654, 'Single', '05'),
    ('v1.03', 3655, 'Single', '07'),
    ('v1.03', 3656, 'Single', '11'),
    ('v1.03', 3657, 'Double', '08'),
    ('v1.03', 3658, 'Double', '13'),
    ('v1.03', 3659, 'Half-Double', '08'),
    ('v1.03', 3660, 'Double', '17'),
    ('v1.03', 3661, 'Single', '02'),
    ('v1.03', 3662, 'Single', '08'),
    ('v1.03', 3663, 'Single', '14'),
    ('v1.03', 3664, 'Single', '18'),
    ('v1.03', 3665, 'Double', '15'),
    ('v1.03', 3666, 'Double', '23'),
    ('v1.03', 3667, 'Half-Double', '18'),
    ('v1.03', 3668, 'Double', '19'),
    ('v1.03', 3669, 'Single', '03'),
    ('v1.03', 3670, 'Single', '06'),
    ('v1.03', 3671, 'Single', '08'),
    ('v1.03', 3672, 'Single', '12'),
    ('v1.03', 3673, 'Double', '06'),
    ('v1.03', 3674, 'Double', '18'),
    ('v1.03', 3675, 'Half-Double', '04'),
    ('v1.03', 3676, 'Single', '15'),
    ('v1.03', 3677, 'Double', '17'),
    ('v1.03', 3678, 'Single', '02'),
    ('v1.03', 3679, 'Single', '05'),
    ('v1.03', 3680, 'Single', '10'),
    ('v1.03', 3681, 'Single', '14'),
    ('v1.03', 3682, 'Double', '09'),
    ('v1.03', 3683, 'Double', '15'),
    ('v1.03', 3684, 'Half-Double', '12'),
    ('v1.03', 3685, 'Double', '17'),
    ('v1.03', 3686, 'Single', '01'),
    ('v1.03', 3687, 'Single', '02'),
    ('v1.03', 3688, 'Single', '06'),
    ('v1.03', 3689, 'Single', '12'),
    ('v1.03', 3690, 'Double', '02'),
    ('v1.03', 3691, 'Double', '13'),
    ('v1.03', 3692, 'Half-Double', '10'),
    ('v1.03', 3695, 'Single', '02'),
    ('v1.03', 3696, 'Single', '03'),
    ('v1.03', 3697, 'Single', '08'),
    ('v1.03', 3698, 'Single', '12'),
    ('v1.03', 3699, 'Double', '06'),
    ('v1.03', 3700, 'Double', '13'),
    ('v1.03', 3701, 'Half-Double', '12'),
    ('v1.03', 3703, 'Single', '02'),
    ('v1.03', 3704, 'Single', '05'),
    ('v1.03', 3705, 'Single', '09'),
    ('v1.03', 3706, 'Single', '17'),
    ('v1.03', 3707, 'Double', '04'),
    ('v1.03', 3708, 'Double', '21'),
    ('v1.03', 3709, 'Half-Double', '09'),
    ('v1.03', 3710, 'Single', '02'),
    ('v1.03', 3711, 'Single', '06'),
    ('v1.03', 3712, 'Single', '08'),
    ('v1.03', 3713, 'Single', '13'),
    ('v1.03', 3714, 'Double', '11'),
    ('v1.03', 3715, 'Double', '14'),
    ('v1.03', 3716, 'Half-Double', '15'),
    ('v1.03', 3717, 'Single', '01'),
    ('v1.03', 3718, 'Single', '05'),
    ('v1.03', 3719, 'Single', '08'),
    ('v1.03', 3720, 'Single', '14'),
    ('v1.03', 3721, 'Double', '06'),
    ('v1.03', 3722, 'Double', '16'),
    ('v1.03', 3723, 'Half-Double', '09'),
    ('v1.03', 3725, 'Single', '18'),
    ('v1.03', 3770, 'Double', '10'),
    ('v1.03', 3772, 'Half-Double', '18'),
    ('v1.03', 3788, 'Single', '02'),
    ('v1.03', 3789, 'Single', '05'),
    ('v1.03', 3790, 'Single', '11'),
    ('v1.03', 3791, 'Single', '17'),
    ('v1.03', 3792, 'Double', '12'),
    ('v1.03', 3793, 'Double', '22'),
    ('v1.03', 3794, 'Half-Double', '11'),
    ('v1.03', 3892, 'Single', '22'),
    ('v1.03', 3917, 'Routine', '22'),
    ('v1.03', 4089, 'Single', '16'),
    ('v1.03', 4091, 'Double', '10'),
    ('v1.03', 4092, 'Double', '16'),
    ('v1.03', 4093, 'Double', '22'),
    ('v1.03', 4095, 'Routine', '22'),
    ('v1.03', 4105, 'Single', '03'),
    ('v1.03', 4106, 'Single', '05'),
    ('v1.03', 4107, 'Single', '09'),
    ('v1.03', 4108, 'Single', '13'),
    ('v1.03', 4109, 'Single', '16'),
    ('v1.03', 4110, 'Single', '19'),
    ('v1.03', 4111, 'Double', '07'),
    ('v1.03', 4112, 'Double', '10'),
    ('v1.03', 4113, 'Double', '14'),
    ('v1.03', 4114, 'Double', '19'),
    ('v1.03', 4115, 'Single', '03'),
    ('v1.03', 4116, 'Single', '08'),
    ('v1.03', 4117, 'Single', '09'),
    ('v1.03', 4118, 'Single', '15'),
    ('v1.03', 4119, 'Single', '18'),
    ('v1.03', 4120, 'Double', '04'),
    ('v1.03', 4121, 'Double', '13'),
    ('v1.03', 4122, 'Double', '17'),
    ('v1.03', 4123, 'Double', '21'),
    ('v1.03', 4126, 'Single', '08'),
    ('v1.03', 4128, 'Single', '15'),
    ('v1.03', 4130, 'Single', '22'),
    ('v1.03', 4132, 'Double', '14'),
    ('v1.03', 4133, 'Double', '17'),
    ('v1.03', 4134, 'Double', '24'),
    ('v1.03', 1224, 'Single', '07'),
    ('v1.03', 1226, 'Single', '16'),
    ('v1.03', 1228, 'Double', '09'),
    ('v1.03', 1229, 'Double', '18'),
    ('v1.03', 4136, 'Single', '01'),
    ('v1.03', 4137, 'Single', '02'),
    ('v1.03', 4138, 'Single', '04'),
    ('v1.03', 4139, 'Single', '09'),
    ('v1.03', 4140, 'Double', '10'),
    ('v1.03', 4141, 'Double', '17'),
    ('v1.03', 4142, 'Single', '03'),
    ('v1.03', 4143, 'Single', '06'),
    ('v1.03', 4144, 'Single', '10'),
    ('v1.03', 4145, 'Single', '16'),
    ('v1.03', 4146, 'Double', '04'),
    ('v1.03', 4147, 'Double', '15'),
    ('v1.03', 4148, 'Double', '16'),
    ('v1.03', 4149, 'Single', '03'),
    ('v1.03', 4150, 'Single', '06'),
    ('v1.03', 4151, 'Single', '13'),
    ('v1.03', 4152, 'Single', '15'),
    ('v1.03', 4153, 'Single', '20'),
    ('v1.03', 4154, 'Double', '12'),
    ('v1.03', 4156, 'Double', '19'),
    ('v1.03', 4157, 'Double', '21'),
    ('v1.03', 4158, 'Single', '05'),
    ('v1.03', 4159, 'Single', '10'),
    ('v1.03', 4160, 'Single', '16'),
    ('v1.03', 4161, 'Single', '18'),
    ('v1.03', 4162, 'Single', '20'),
    ('v1.03', 4163, 'Single', '22'),
    ('v1.03', 4164, 'Double', '14'),
    ('v1.03', 4165, 'Double', '18'),
    ('v1.03', 4166, 'Double', '22'),
    ('v1.03', 4167, 'Single', '02'),
    ('v1.03', 4168, 'Single', '09'),
    ('v1.03', 4170, 'Single', '15'),
    ('v1.03', 4172, 'Single', '21'),
    ('v1.03', 4173, 'Double', '09'),
    ('v1.03', 4174, 'Double', '14'),
    ('v1.03', 4175, 'Double', '17'),
    ('v1.03', 4176, 'Single', '06'),
    ('v1.03', 4178, 'Single', '21'),
    ('v1.03', 4179, 'Single', '24'),
    ('v1.03', 4182, 'Double', '24'),
    ('v1.03', 4183, 'Single', '09'),
    ('v1.03', 4184, 'Single', '13'),
    ('v1.03', 4185, 'Single', '15'),
    ('v1.03', 4186, 'Single', '17'),
    ('v1.03', 4187, 'Single', '20'),
    ('v1.03', 4188, 'Single', '22'),
    ('v1.03', 4189, 'Double', '06'),
    ('v1.03', 4190, 'Double', '09'),
    ('v1.03', 4191, 'Double', '14'),
    ('v1.03', 4192, 'Double', '17'),
    ('v1.03', 4193, 'Double', '19'),
    ('v1.03', 4194, 'Double', '21'),
    ('v1.03', 4195, 'Double', '24'),
    ('v1.03', 4207, 'Single', '01'),
    ('v1.03', 4208, 'Single', '04'),
    ('v1.03', 4209, 'Single', '09'),
    ('v1.03', 4210, 'Single', '12'),
    ('v1.03', 4211, 'Single', '17'),
    ('v1.03', 4212, 'Double', '07'),
    ('v1.03', 4213, 'Double', '11'),
    ('v1.03', 4214, 'Double', '18'),
    ('v1.03', 4215, 'Double', '22'),
    ('v1.03', 4218, 'Single', '04'),
    ('v1.03', 4219, 'Single', '09'),
    ('v1.03', 4220, 'Single', '11'),
    ('v1.03', 4221, 'Single', '16'),
    ('v1.03', 4222, 'Single', '18'),
    ('v1.03', 4223, 'Double', '11'),
    ('v1.03', 4225, 'Double', '18'),
    ('v1.03', 4226, 'Half-Double', '12'),
    ('v1.03', 4227, 'Routine', '14'),
    ('v1.03', 4268, 'Single', '19'),
    ('v1.05', 2981, 'Double', '13'),
    ('v1.05', 3075, 'Single', '23'),
    ('v1.05', 3143, 'Double', '15'),
    ('v1.05', 3226, 'Single', '20'),
    ('v1.05', 3530, 'Single', '18'),
    ('v1.05', 3535, 'Double', '16'),
    ('v1.05', 3536, 'Double', '14'),
    ('v1.05', 3538, 'Single', '17'),
    ('v1.05', 3574, 'Double', '17'),
    ('v1.05', 3590, 'Half-Double', '14'),
    ('v1.05', 3597, 'Half-Double', '23'),
    ('v1.05', 3795, 'Double', '19'),
    ('v1.05', 3972, 'Double', '13'),
    ('v1.05', 4171, 'Single', '16'),
    ('v1.05', 4177, 'Single', '14'),
    ('v1.05', 4180, 'Double', '15'),
    ('v1.05', 4181, 'Double', '23'),
    ('v1.05', 4182, 'Double', '25'),
    ('v1.05', 4229, 'Single', '19'),
    ('v1.05', 4230, 'Double', '18'),
    ('v1.05', 4242, 'Double', '24'),
    ('v1.05', 4287, 'Single', '10'),
    ('v1.05', 4288, 'Single', '13'),
    ('v1.05', 4289, 'Single', '17'),
    ('v1.05', 4290, 'Single', '19'),
    ('v1.05', 4291, 'Double', '12'),
    ('v1.05', 4292, 'Double', '18'),
    ('v1.05', 4293, 'Double', '22'),
    ('v1.05', 4294, 'Double', '24'),
    ('v1.05', 4297, 'Single', '19'),
    ('v1.05', 4298, 'Double', '20'),
    ('v1.05', 4299, 'Double', '22'),
    ('v1.05', 4233, 'Single', '17'),
    ('v1.05', 4234, 'Double', '13'),
    ('v1.05', 4235, 'Double', '19'),
    ('v1.05', 4307, 'Single', '15'),
    ('v1.05', 4308, 'Single', '17'),
    ('v1.05', 4313, 'Single', '16'),
    ('v1.05', 4314, 'Double', '11'),
    ('v1.06', 2973, 'Routine', '14'),
    ('v1.06', 2999, 'Routine', '16'),
    ('v1.06', 3000, 'Routine', '15'),
    ('v1.06', 3075, 'Single', '22'),
    ('v1.06', 3079, 'Routine', '15'),
    ('v1.06', 3088, 'Routine', '15'),
    ('v1.06', 3193, 'Routine', '14'),
    ('v1.06', 3564, 'Half-Double', '19'),
    ('v1.06', 3567, 'Routine', '15'),
    ('v1.06', 3575, 'Routine', '16'),
    ('v1.06', 3580, 'Half-Double', '21'),
    ('v1.06', 3606, 'Routine', '13'),
    ('v1.06', 4124, 'Routine', '15'),
    ('v1.06', 4196, 'Routine', '14'),
    ('v1.06', 4216, 'Double', '24'),
    ('v1.06', 4255, 'Single', '23'),
    ('v1.06', 4334, 'Single', '18'), -- Arcade Chart Info: https://youtu.be/thF0Y3n2XYo?t=5
    ('v1.06', 1227, 'Single', '19'),
    ('v1.06', 1230, 'Double', '20'),
    ('v1.07', 3126, 'Routine', '13'),
    ('v1.07', 3159, 'Routine', '13'),
    ('v1.07', 3537, 'Half-Double', '15'),
    ('v1.07', 3576, 'Half-Double', '13'),
    ('v1.07', 3588, 'Routine', '11'),
    ('v1.07', 3591, 'Routine', '11'),
    ('v1.07', 3594, 'Routine', '14'),
    ('v1.07', 3748, 'Routine', '18'),
    ('v1.07', 4088, 'Routine', '15'),
    ('v1.07', 4236, 'Routine', '14'),
    ('v1.07', 4245, 'Single', '15'),
    ('v1.07', 4272, 'Routine', '17'),
    ('v1.07', 4278, 'Single', '09'),
    ('v1.07', 4280, 'Single', '15'),
    ('v1.07', 4281, 'Double', '13'),
    ('v1.07', 4335, 'Double', '19'),
    ('v1.09', 17, 'Single', '04'),
    ('v1.09', 18, 'Single', '07'),
    ('v1.09', 19, 'Single', '08'),
    ('v1.09', 20, 'Single', '13'),
    ('v1.09', 21, 'Single', '16'),
    ('v1.09', 22, 'Single', '17'),
    ('v1.09', 23, 'Double', '08'),
    ('v1.09', 24, 'Double', '18'),
    ('v1.09', 25, 'Double', '20'),
    ('v1.09', 26, 'Double Performance', '03'),
    ('v1.09', 27, 'Single', '02'),
    ('v1.09', 28, 'Single', '04'),
    ('v1.09', 29, 'Single', '06'),
    ('v1.09', 30, 'Single', '08'),
    ('v1.09', 31, 'Single', '09'),
    ('v1.09', 32, 'Single', '16'),
    ('v1.09', 33, 'Single', '17'),
    ('v1.09', 34, 'Double', '07'),
    ('v1.09', 35, 'Double', '16'),
    ('v1.09', 36, 'Single Performance', '03'),
    ('v1.09', 37, 'Double Performance', '05'),
    ('v1.09', 44, 'Single', '03'),
    ('v1.09', 45, 'Single', '05'),
    ('v1.09', 46, 'Single', '11'),
    ('v1.09', 47, 'Single', '14'),
    ('v1.09', 48, 'Single', '20'),
    ('v1.09', 49, 'Single', '22'),
    ('v1.09', 50, 'Double', '14'),
    ('v1.09', 51, 'Double', '17'),
    ('v1.09', 52, 'Double', '23'),
    ('v1.09', 53, 'Single', '04'),
    ('v1.09', 54, 'Single', '07'),
    ('v1.09', 55, 'Single', '08'),
    ('v1.09', 56, 'Single', '10'),
    ('v1.09', 57, 'Single', '16'),
    ('v1.09', 58, 'Double', '08'),
    ('v1.09', 59, 'Double', '17'),
    ('v1.09', 60, 'Double', '19'),
    ('v1.09', 61, 'Double Performance', '03'),
    ('v1.09', 70, 'Single', '03'),
    ('v1.09', 71, 'Single', '07'),
    ('v1.09', 72, 'Single', '12'),
    ('v1.09', 73, 'Single', '15'),
    ('v1.09', 74, 'Double', '09'),
    ('v1.09', 75, 'Double', '19'),
    ('v1.09', 80, 'Single', '02'),
    ('v1.09', 81, 'Single', '06'),
    ('v1.09', 82, 'Single', '07'),
    ('v1.09', 83, 'Single', '09'),
    ('v1.09', 84, 'Single', '15'),
    ('v1.09', 85, 'Single', '17'),
    ('v1.09', 86, 'Double', '15'),
    ('v1.09', 87, 'Double', '17'),
    ('v1.09', 88, 'Double Performance', '03'),
    ('v1.09', 89, 'Single', '04'),
    ('v1.09', 90, 'Single', '07'),
    ('v1.09', 91, 'Single', '09'),
    ('v1.09', 92, 'Single', '11'),
    ('v1.09', 93, 'Single', '16'),
    ('v1.09', 94, 'Single', '21'),
    ('v1.09', 95, 'Double', '12'),
    ('v1.09', 96, 'Double', '17'),
    ('v1.09', 97, 'Double', '19'),
    ('v1.09', 104, 'Double', '07'),
    ('v1.09', 105, 'Double', '15'),
    ('v1.09', 106, 'Single', '06'),
    ('v1.09', 107, 'Single', '15'),
    ('v1.09', 108, 'Single', '03'),
    ('v1.09', 109, 'Single', '06'),
    ('v1.09', 110, 'Single', '09'),
    ('v1.09', 111, 'Single', '17'),
    ('v1.09', 112, 'Single', '18'),
    ('v1.09', 113, 'Double', '06'),
    ('v1.09', 114, 'Double', '20'),
    ('v1.09', 136, 'Single', '04'),
    ('v1.09', 137, 'Single', '06'),
    ('v1.09', 138, 'Single', '08'),
    ('v1.09', 139, 'Single', '15'),
    ('v1.09', 140, 'Double', '07'),
    ('v1.09', 141, 'Double', '16'),
    ('v1.09', 142, 'Double', '07'),
    ('v1.09', 143, 'Double', '14'),
    ('v1.09', 144, 'Single', '02'),
    ('v1.09', 145, 'Single', '04'),
    ('v1.09', 146, 'Single', '06'),
    ('v1.09', 147, 'Single', '12'),
    ('v1.09', 148, 'Single', '02'),
    ('v1.09', 149, 'Single', '04'),
    ('v1.09', 150, 'Single', '05'),
    ('v1.09', 151, 'Single', '12'),
    ('v1.09', 152, 'Double', '04'),
    ('v1.09', 153, 'Double', '14'),
    ('v1.09', 154, 'Double', '06'),
    ('v1.09', 155, 'Double', '16'),
    ('v1.09', 156, 'Double', '17'),
    ('v1.09', 157, 'Double', '22'),
    ('v1.09', 158, 'Single', '03'),
    ('v1.09', 159, 'Single', '05'),
    ('v1.09', 160, 'Single', '08'),
    ('v1.09', 161, 'Single', '15'),
    ('v1.09', 162, 'Single', '04'),
    ('v1.09', 163, 'Single', '07'),
    ('v1.09', 164, 'Single', '10'),
    ('v1.09', 165, 'Single', '11'),
    ('v1.09', 166, 'Single', '15'),
    ('v1.09', 167, 'Single', '19'),
    ('v1.09', 168, 'Double', '11'),
    ('v1.09', 169, 'Double', '19'),
    ('v1.09', 170, 'Double', '21'),
    ('v1.09', 171, 'Double', '23'),
    ('v1.09', 172, 'Double', '12'),
    ('v1.09', 173, 'Double', '19'),
    ('v1.09', 174, 'Single', '03'),
    ('v1.09', 175, 'Single', '05'),
    ('v1.09', 176, 'Single', '09'),
    ('v1.09', 177, 'Single', '10'),
    ('v1.09', 178, 'Single', '15'),
    ('v1.09', 188, 'Double', '11'),
    ('v1.09', 189, 'Double', '16'),
    ('v1.09', 190, 'Single', '03'),
    ('v1.09', 191, 'Single', '07'),
    ('v1.09', 192, 'Single', '09'),
    ('v1.09', 193, 'Single', '12'),
    ('v1.09', 194, 'Single', '16'),
    ('v1.09', 195, 'Single', '02'),
    ('v1.09', 196, 'Single', '05'),
    ('v1.09', 197, 'Single', '08'),
    ('v1.09', 198, 'Single', '11'),
    ('v1.09', 199, 'Single', '16'),
    ('v1.09', 200, 'Double', '17'),
    ('v1.09', 201, 'Single Performance', '03'),
    ('v1.09', 202, 'Double Performance', '03'),
    ('v1.09', 203, 'Routine', '19'),
    ('v1.09', 204, 'Double', '06'),
    ('v1.09', 205, 'Double', '15'),
    ('v1.09', 206, 'Double', '20'),
    ('v1.09', 207, 'Single', '03'),
    ('v1.09', 208, 'Single', '07'),
    ('v1.09', 209, 'Single', '10'),
    ('v1.09', 210, 'Single', '15'),
    ('v1.09', 211, 'Single', '19'),
    ('v1.09', 216, 'Double', '15'),
    ('v1.09', 217, 'Single', '03'),
    ('v1.09', 218, 'Single', '05'),
    ('v1.09', 219, 'Single', '08'),
    ('v1.09', 220, 'Single', '12'),
    ('v1.09', 221, 'Single Performance', '02'),
    ('v1.09', 222, 'Double Performance', '04'),
    ('v1.09', 223, 'Double Performance', '06'),
    ('v1.09', 224, 'Double Performance', '06'),
    ('v1.09', 225, 'Single Performance', '03'),
    ('v1.09', 226, 'Double', '14'),
    ('v1.09', 227, 'Single', '06'),
    ('v1.09', 228, 'Single', '04'),
    ('v1.09', 229, 'Single', '06'),
    ('v1.09', 230, 'Single', '08'),
    ('v1.09', 231, 'Single', '15'),
    ('v1.09', 232, 'Double', '11'),
    ('v1.09', 233, 'Double', '17'),
    ('v1.09', 234, 'Double', '19'),
    ('v1.09', 235, 'Double', '10'),
    ('v1.09', 236, 'Double', '13'),
    ('v1.09', 237, 'Double', '19'),
    ('v1.09', 238, 'Double', '21'),
    ('v1.09', 239, 'Single', '03'),
    ('v1.09', 240, 'Single', '05'),
    ('v1.09', 241, 'Single', '10'),
    ('v1.09', 242, 'Single', '13'),
    ('v1.09', 243, 'Single', '19'),
    ('v1.09', 244, 'Single', '02'),
    ('v1.09', 245, 'Single', '04'),
    ('v1.09', 246, 'Single', '09'),
    ('v1.09', 247, 'Double Performance', '03'),
    ('v1.09', 248, 'Double Performance', '03'),
    ('v1.09', 249, 'Single Performance', '02'),
    ('v1.09', 250, 'Double', '13'),
    ('v1.09', 251, 'Single', '04'),
    ('v1.09', 252, 'Single', '06'),
    ('v1.09', 253, 'Single', '08'),
    ('v1.09', 254, 'Single', '13'),
    ('v1.09', 255, 'Single', '02'),
    ('v1.09', 256, 'Single', '04'),
    ('v1.09', 257, 'Single', '06'),
    ('v1.09', 258, 'Single', '09'),
    ('v1.09', 259, 'Single', '13'),
    ('v1.09', 260, 'Single Performance', '04'),
    ('v1.09', 261, 'Double Performance', '04'),
    ('v1.09', 262, 'Double Performance', '07'),
    ('v1.09', 263, 'Double Performance', '04'),
    ('v1.09', 264, 'Double Performance', '06'),
    ('v1.09', 265, 'Single Performance', '04'),
    ('v1.09', 266, 'Double', '15'),
    ('v1.09', 267, 'Single', '02'),
    ('v1.09', 268, 'Single', '04'),
    ('v1.09', 269, 'Single', '06'),
    ('v1.09', 270, 'Single', '12'),
    ('v1.09', 271, 'Single', '14'),
    ('v1.09', 272, 'Single', '04'),
    ('v1.09', 273, 'Single', '07'),
    ('v1.09', 274, 'Single', '09'),
    ('v1.09', 275, 'Single', '15'),
    ('v1.09', 276, 'Single', '17'),
    ('v1.09', 277, 'Single', '20'),
    ('v1.09', 278, 'Double', '12'),
    ('v1.09', 279, 'Double', '17'),
    ('v1.09', 280, 'Double', '18'),
    ('v1.09', 281, 'Double', '19'),
    ('v1.09', 282, 'Double', '08'),
    ('v1.09', 283, 'Double', '16'),
    ('v1.09', 284, 'Single', '03'),
    ('v1.09', 285, 'Single', '07'),
    ('v1.09', 286, 'Single', '10'),
    ('v1.09', 287, 'Single', '13'),
    ('v1.09', 288, 'Single', '04'),
    ('v1.09', 289, 'Single', '06'),
    ('v1.09', 290, 'Single', '09'),
    ('v1.09', 291, 'Single', '10'),
    ('v1.09', 293, 'Single', '19'),
    ('v1.09', 294, 'Double', '11'),
    ('v1.09', 295, 'Double', '17'),
    ('v1.09', 296, 'Double', '11'),
    ('v1.09', 297, 'Double', '21'),
    ('v1.09', 298, 'Double', '23'),
    ('v1.09', 299, 'Single', '04'),
    ('v1.09', 300, 'Single', '07'),
    ('v1.09', 301, 'Single', '08'),
    ('v1.09', 302, 'Single', '13'),
    ('v1.09', 303, 'Single', '15'),
    ('v1.09', 304, 'Single', '19'),
    ('v1.09', 305, 'Single', '08'),
    ('v1.09', 306, 'Single', '21'),
    ('v1.09', 307, 'Double', '13'),
    ('v1.09', 321, 'Single', '04'),
    ('v1.09', 322, 'Single', '05'),
    ('v1.09', 323, 'Single', '06'),
    ('v1.09', 324, 'Single', '10'),
    ('v1.09', 325, 'Single', '16'),
    ('v1.09', 326, 'Double', '12'),
    ('v1.09', 327, 'Double', '19'),
    ('v1.09', 328, 'Double', '11'),
    ('v1.09', 329, 'Double', '20'),
    ('v1.09', 330, 'Double', '21'),
    ('v1.09', 331, 'Single', '04'),
    ('v1.09', 332, 'Single', '07'),
    ('v1.09', 333, 'Single', '10'),
    ('v1.09', 334, 'Single', '18'),
    ('v1.09', 335, 'Single', '19'),
    ('v1.09', 336, 'Single', '04'),
    ('v1.09', 337, 'Single', '06'),
    ('v1.09', 338, 'Single', '10'),
    ('v1.09', 339, 'Single', '16'),
    ('v1.09', 340, 'Single', '19'),
    ('v1.09', 341, 'Single', '21'),
    ('v1.09', 342, 'Double', '19'),
    ('v1.09', 343, 'Double', '22'),
    ('v1.09', 344, 'Double', '23'),
    ('v1.09', 352, 'Single', '02'),
    ('v1.09', 353, 'Single', '07'),
    ('v1.09', 354, 'Single', '12'),
    ('v1.09', 355, 'Single', '17'),
    ('v1.09', 356, 'Single', '18'),
    ('v1.09', 357, 'Double', '12'),
    ('v1.09', 358, 'Double', '19'),
    ('v1.09', 359, 'Double', '20'),
    ('v1.09', 360, 'Double Performance', '07'),
    ('v1.09', 361, 'Double', '07'),
    ('v1.09', 362, 'Double', '18'),
    ('v1.09', 363, 'Single', '04'),
    ('v1.09', 364, 'Single', '06'),
    ('v1.09', 365, 'Single', '08'),
    ('v1.09', 366, 'Single', '14'),
    ('v1.09', 367, 'Single', '12'),
    ('v1.09', 368, 'Single', '20'),
    ('v1.09', 369, 'Double', '14'),
    ('v1.09', 370, 'Double', '23'),
    ('v1.09', 371, 'Single', '16'),
    ('v1.09', 372, 'Single', '17'),
    ('v1.09', 373, 'Routine', '20'),
    ('v1.09', 374, 'Double Performance', '05'),
    ('v1.09', 375, 'Double', '17'),
    ('v1.09', 376, 'Single', '03'),
    ('v1.09', 377, 'Single', '05'),
    ('v1.09', 378, 'Single', '07'),
    ('v1.09', 379, 'Single', '08'),
    ('v1.09', 380, 'Single', '13'),
    ('v1.09', 389, 'Double', '18'),
    ('v1.09', 390, 'Single', '04'),
    ('v1.09', 391, 'Single', '06'),
    ('v1.09', 392, 'Single', '08'),
    ('v1.09', 393, 'Single', '17'),
    ('v1.09', 394, 'Single Performance', '03'),
    ('v1.09', 395, 'Double Performance', '06'),
    ('v1.09', 396, 'Double', '10'),
    ('v1.09', 397, 'Double', '22'),
    ('v1.09', 398, 'Single', '03'),
    ('v1.09', 399, 'Single', '07'),
    ('v1.09', 400, 'Single', '09'),
    ('v1.09', 401, 'Single', '20'),
    ('v1.09', 402, 'Single', '21'),
    ('v1.09', 403, 'Single', '11'),
    ('v1.09', 404, 'Single', '19'),
    ('v1.09', 405, 'Double', '13'),
    ('v1.09', 406, 'Double', '22'),
    ('v1.09', 407, 'Double', '11'),
    ('v1.09', 408, 'Double', '20'),
    ('v1.09', 409, 'Single', '07'),
    ('v1.09', 410, 'Single', '19'),
    ('v1.09', 414, 'Single', '11'),
    ('v1.09', 415, 'Single', '16'),
    ('v1.09', 416, 'Double', '23'),
    ('v1.09', 417, 'Double', '17'),
    ('v1.09', 418, 'Double', '19'),
    ('v1.09', 419, 'Single', '02'),
    ('v1.09', 420, 'Single', '05'),
    ('v1.09', 421, 'Single', '06'),
    ('v1.09', 422, 'Single', '09'),
    ('v1.09', 423, 'Single', '14'),
    ('v1.09', 424, 'Single Performance', '03'),
    ('v1.09', 425, 'Double Performance', '05'),
    ('v1.09', 432, 'Single', '03'),
    ('v1.09', 433, 'Single', '05'),
    ('v1.09', 434, 'Single', '08'),
    ('v1.09', 435, 'Single', '15'),
    ('v1.09', 436, 'Double', '17'),
    ('v1.09', 437, 'Single Performance', '05'),
    ('v1.09', 443, 'Single', '03'),
    ('v1.09', 444, 'Single', '05'),
    ('v1.09', 445, 'Single', '09'),
    ('v1.09', 446, 'Single', '17'),
    ('v1.09', 447, 'Double', '10'),
    ('v1.09', 448, 'Double', '18'),
    ('v1.09', 449, 'Double', '19'),
    ('v1.09', 450, 'Double', '13'),
    ('v1.09', 451, 'Double', '19'),
    ('v1.09', 452, 'Single', '04'),
    ('v1.09', 453, 'Single', '07'),
    ('v1.09', 454, 'Single', '09'),
    ('v1.09', 455, 'Single', '14'),
    ('v1.09', 456, 'Single', '18'),
    ('v1.09', 474, 'Single', '01'),
    ('v1.09', 475, 'Single', '03'),
    ('v1.09', 476, 'Single', '06'),
    ('v1.09', 477, 'Single', '13'),
    ('v1.09', 478, 'Double', '06'),
    ('v1.09', 479, 'Double', '13'),
    ('v1.09', 486, 'Double', '07'),
    ('v1.09', 487, 'Double', '18'),
    ('v1.09', 488, 'Single', '02'),
    ('v1.09', 489, 'Single', '04'),
    ('v1.09', 490, 'Single', '07'),
    ('v1.09', 491, 'Single', '16'),
    ('v1.09', 505, 'Single', '09'),
    ('v1.09', 506, 'Single', '14'),
    ('v1.09', 507, 'Single', '19'),
    ('v1.09', 508, 'Double', '16'),
    ('v1.09', 509, 'Double', '20'),
    ('v1.09', 510, 'Double', '10'),
    ('v1.09', 511, 'Double', '17'),
    ('v1.09', 512, 'Double', '18'),
    ('v1.09', 513, 'Single', '02'),
    ('v1.09', 514, 'Single', '03'),
    ('v1.09', 515, 'Single', '06'),
    ('v1.09', 516, 'Single', '07'),
    ('v1.09', 517, 'Single', '09'),
    ('v1.09', 518, 'Single', '16'),
    ('v1.09', 519, 'Single', '17'),
    ('v1.09', 520, 'Single', '03'),
    ('v1.09', 521, 'Single', '07'),
    ('v1.09', 522, 'Single', '10'),
    ('v1.09', 523, 'Single', '20'),
    ('v1.09', 524, 'Single', '21'),
    ('v1.09', 525, 'Double', '13'),
    ('v1.09', 526, 'Double', '22'),
    ('v1.09', 532, 'Single', '02'),
    ('v1.09', 533, 'Single', '05'),
    ('v1.09', 534, 'Single', '15'),
    ('v1.09', 535, 'Double', '07'),
    ('v1.09', 536, 'Double', '17'),
    ('v1.09', 537, 'Double', '14'),
    ('v1.09', 538, 'Double', '22'),
    ('v1.09', 539, 'Single', '04'),
    ('v1.09', 540, 'Single', '06'),
    ('v1.09', 541, 'Single', '08'),
    ('v1.09', 542, 'Single', '19'),
    ('v1.09', 543, 'Single', '02'),
    ('v1.09', 544, 'Single', '03'),
    ('v1.09', 545, 'Single', '05'),
    ('v1.09', 546, 'Single', '08'),
    ('v1.09', 547, 'Single', '17'),
    ('v1.09', 548, 'Double', '10'),
    ('v1.09', 549, 'Double', '18'),
    ('v1.09', 556, 'Single', '04'),
    ('v1.09', 557, 'Single', '07'),
    ('v1.09', 558, 'Single', '10'),
    ('v1.09', 559, 'Single', '17'),
    ('v1.09', 560, 'Double', '14'),
    ('v1.09', 561, 'Double', '17'),
    ('v1.09', 562, 'Single Performance', '03'),
    ('v1.09', 563, 'Double Performance', '06'),
    ('v1.09', 564, 'Double Performance', '02'),
    ('v1.09', 565, 'Double', '21'),
    ('v1.09', 566, 'Double', '24'),
    ('v1.09', 567, 'Single', '03'),
    ('v1.09', 568, 'Single', '05'),
    ('v1.09', 569, 'Single', '08'),
    ('v1.09', 570, 'Single', '17'),
    ('v1.09', 571, 'Single', '23'),
    ('v1.09', 575, 'Double', '22'),
    ('v1.09', 576, 'Double', '25'),
    ('v1.09', 577, 'Single', '11'),
    ('v1.09', 578, 'Single', '19'),
    ('v1.09', 579, 'Single', '08'),
    ('v1.09', 580, 'Single', '18'),
    ('v1.09', 581, 'Double', '20'),
    ('v1.09', 584, 'Single', '03'),
    ('v1.09', 585, 'Single', '05'),
    ('v1.09', 586, 'Single', '08'),
    ('v1.09', 587, 'Single', '16'),
    ('v1.09', 588, 'Single', '17'),
    ('v1.09', 589, 'Single Performance', '15'),
    ('v1.09', 590, 'Routine', '13'),
    ('v1.09', 591, 'Double Performance', '06'),
    ('v1.09', 592, 'Single Performance', '04'),
    ('v1.09', 593, 'Double', '18'),
    ('v1.09', 594, 'Single', '07'),
    ('v1.09', 595, 'Single', '16'),
    ('v1.09', 596, 'Single', '03'),
    ('v1.09', 597, 'Single', '09'),
    ('v1.09', 598, 'Single', '18'),
    ('v1.09', 599, 'Single', '20'),
    ('v1.09', 600, 'Double', '07'),
    ('v1.09', 601, 'Double', '20'),
    ('v1.09', 602, 'Double', '10'),
    ('v1.09', 603, 'Double', '18'),
    ('v1.09', 604, 'Double', '21'),
    ('v1.09', 605, 'Single', '04'),
    ('v1.09', 606, 'Single', '06'),
    ('v1.09', 607, 'Single', '08'),
    ('v1.09', 608, 'Single', '17'),
    ('v1.09', 614, 'Double', '14'),
    ('v1.09', 615, 'Double', '20'),
    ('v1.09', 616, 'Double', '23'),
    ('v1.09', 617, 'Single', '04'),
    ('v1.09', 618, 'Single', '06'),
    ('v1.09', 619, 'Single', '08'),
    ('v1.09', 620, 'Single', '12'),
    ('v1.09', 621, 'Single', '16'),
    ('v1.09', 622, 'Single', '19'),
    ('v1.09', 623, 'Single', '20'),
    ('v1.09', 624, 'Single', '03'),
    ('v1.09', 625, 'Single', '07'),
    ('v1.09', 626, 'Single', '12'),
    ('v1.09', 627, 'Single', '17'),
    ('v1.09', 628, 'Single', '19'),
    ('v1.09', 629, 'Double', '13'),
    ('v1.09', 630, 'Double', '20'),
    ('v1.09', 631, 'Double', '22'),
    ('v1.09', 632, 'Single Performance', '10'),
    ('v1.09', 633, 'Double Performance', '02'),
    ('v1.09', 634, 'Single Performance', '01'),
    ('v1.09', 635, 'Double', '08'),
    ('v1.09', 636, 'Double', '15'),
    ('v1.09', 637, 'Single', '02'),
    ('v1.09', 638, 'Single', '06'),
    ('v1.09', 639, 'Single', '09'),
    ('v1.09', 640, 'Single', '14'),
    ('v1.09', 641, 'Single', '16'),
    ('v1.09', 642, 'Single', '22'),
    ('v1.09', 643, 'Double', '24'),
    ('v1.09', 644, 'Double', '17'),
    ('v1.09', 645, 'Double', '19'),
    ('v1.09', 646, 'Double', '20'),
    ('v1.09', 647, 'Single', '02'),
    ('v1.09', 648, 'Single', '05'),
    ('v1.09', 649, 'Single', '08'),
    ('v1.09', 650, 'Single', '09'),
    ('v1.09', 651, 'Single', '15'),
    ('v1.09', 652, 'Single', '16'),
    ('v1.09', 653, 'Single', '18'),
    ('v1.09', 654, 'Single Performance', '03'),
    ('v1.09', 655, 'Double Performance', '07'),
    ('v1.09', 664, 'Single', '04'),
    ('v1.09', 665, 'Single', '07'),
    ('v1.09', 666, 'Single', '11'),
    ('v1.09', 667, 'Single', '16'),
    ('v1.09', 668, 'Single', '18'),
    ('v1.09', 669, 'Single', '23'),
    ('v1.09', 670, 'Double', '16'),
    ('v1.09', 671, 'Double', '25'),
    ('v1.09', 672, 'Routine', '10'),
    ('v1.09', 678, 'Single', '05'),
    ('v1.09', 679, 'Single', '11'),
    ('v1.09', 680, 'Single', '17'),
    ('v1.09', 681, 'Single', '18'),
    ('v1.09', 682, 'Double', '11'),
    ('v1.09', 683, 'Double', '18'),
    ('v1.09', 684, 'Double', '22'),
    ('v1.09', 697, 'Double', '09'),
    ('v1.09', 698, 'Double', '21'),
    ('v1.09', 699, 'Double', '22'),
    ('v1.09', 700, 'Single', '03'),
    ('v1.09', 701, 'Single', '04'),
    ('v1.09', 702, 'Single', '07'),
    ('v1.09', 703, 'Single', '18'),
    ('v1.09', 704, 'Single', '20'),
    ('v1.09', 705, 'Single', '21'),
    ('v1.09', 706, 'Single', '07'),
    ('v1.09', 707, 'Single', '16'),
    ('v1.09', 708, 'Single', '17'),
    ('v1.09', 709, 'Single', '21'),
    ('v1.09', 710, 'Single', '22'),
    ('v1.09', 711, 'Double', '18'),
    ('v1.09', 712, 'Double', '23'),
    ('v1.09', 713, 'Double', '24'),
    ('v1.09', 714, 'Double', '15'),
    ('v1.09', 715, 'Double', '23'),
    ('v1.09', 716, 'Single', '15'),
    ('v1.09', 717, 'Single', '21'),
    ('v1.09', 718, 'Single', '16'),
    ('v1.09', 719, 'Single', '24'),
    ('v1.09', 720, 'Double', '18'),
    ('v1.09', 721, 'Double', '26'),
    ('v1.09', 724, 'Single', '19'),
    ('v1.09', 725, 'Double', '20'),
    ('v1.09', 739, 'Single', '05'),
    ('v1.09', 740, 'Single', '14'),
    ('v1.09', 741, 'Double', '15'),
    ('v1.09', 742, 'Double Performance', '05'),
    ('v1.09', 753, 'Single', '03'),
    ('v1.09', 754, 'Single', '04'),
    ('v1.09', 755, 'Single', '06'),
    ('v1.09', 756, 'Single', '07'),
    ('v1.09', 757, 'Single', '09'),
    ('v1.09', 758, 'Single', '16'),
    ('v1.09', 759, 'Double', '13'),
    ('v1.09', 760, 'Double', '18'),
    ('v1.09', 761, 'Double Performance', '08'),
    ('v1.09', 762, 'Double', '08'),
    ('v1.09', 763, 'Single', '06'),
    ('v1.09', 764, 'Single', '16'),
    ('v1.09', 774, 'Single', '07'),
    ('v1.09', 775, 'Single', '18'),
    ('v1.09', 798, 'Single', '03'),
    ('v1.09', 799, 'Single', '07'),
    ('v1.09', 800, 'Single', '12'),
    ('v1.09', 801, 'Single', '20'),
    ('v1.09', 802, 'Double', '14'),
    ('v1.09', 803, 'Double', '18'),
    ('v1.09', 804, 'Double', '22'),
    ('v1.09', 805, 'Single Performance', '02'),
    ('v1.09', 806, 'Double Performance', '03'),
    ('v1.09', 807, 'Routine', '12'),
    ('v1.09', 808, 'Double', '08'),
    ('v1.09', 809, 'Double', '17'),
    ('v1.09', 810, 'Double', '24'),
    ('v1.09', 811, 'Single', '04'),
    ('v1.09', 812, 'Single', '06'),
    ('v1.09', 813, 'Single', '08'),
    ('v1.09', 814, 'Single', '10'),
    ('v1.09', 815, 'Single', '15'),
    ('v1.09', 816, 'Single', '18'),
    ('v1.09', 817, 'Single', '21'),
    ('v1.09', 818, 'Single', '23'),
    ('v1.09', 838, 'Single', '21'),
    ('v1.09', 839, 'Single', '23'),
    ('v1.09', 840, 'Double', '22'),
    ('v1.09', 841, 'Double', '25'),
    ('v1.09', 842, 'Double Performance', '03'),
    ('v1.09', 843, 'Single Performance', '01'),
    ('v1.09', 844, 'Double', '12'),
    ('v1.09', 845, 'Double', '15'),
    ('v1.09', 846, 'Double', '18'),
    ('v1.09', 847, 'Single', '04'),
    ('v1.09', 848, 'Single', '07'),
    ('v1.09', 849, 'Single', '10'),
    ('v1.09', 850, 'Single', '18'),
    ('v1.09', 857, 'Double Performance', '04'),
    ('v1.09', 858, 'Single Performance', '05'),
    ('v1.09', 859, 'Double', '17'),
    ('v1.09', 860, 'Single', '03'),
    ('v1.09', 861, 'Single', '05'),
    ('v1.09', 862, 'Single', '16'),
    ('v1.09', 863, 'Single', '17'),
    ('v1.09', 864, 'Single', '04'),
    ('v1.09', 865, 'Single', '06'),
    ('v1.09', 866, 'Single', '09'),
    ('v1.09', 867, 'Single', '17'),
    ('v1.09', 868, 'Single', '19'),
    ('v1.09', 869, 'Double', '09'),
    ('v1.09', 870, 'Double', '21'),
    ('v1.09', 871, 'Double', '10'),
    ('v1.09', 872, 'Double', '18'),
    ('v1.09', 873, 'Double Performance', '01'),
    ('v1.09', 874, 'Single', '03'),
    ('v1.09', 875, 'Single', '06'),
    ('v1.09', 876, 'Single', '08'),
    ('v1.09', 877, 'Single', '17'),
    ('v1.09', 878, 'Single', '04'),
    ('v1.09', 879, 'Single', '07'),
    ('v1.09', 880, 'Single', '10'),
    ('v1.09', 881, 'Single', '17'),
    ('v1.09', 882, 'Double', '11'),
    ('v1.09', 883, 'Double', '20'),
    ('v1.09', 884, 'Double Performance', '03'),
    ('v1.09', 885, 'Double Performance', '03'),
    ('v1.09', 886, 'Double', '15'),
    ('v1.09', 887, 'Double', '19'),
    ('v1.09', 888, 'Double', '20'),
    ('v1.09', 889, 'Single', '03'),
    ('v1.09', 890, 'Single', '07'),
    ('v1.09', 891, 'Single', '12'),
    ('v1.09', 892, 'Single', '15'),
    ('v1.09', 893, 'Single', '19'),
    ('v1.09', 894, 'Single', '21'),
    ('v1.09', 895, 'Single', '12'),
    ('v1.09', 896, 'Single', '18'),
    ('v1.09', 897, 'Double', '13'),
    ('v1.09', 898, 'Double', '19'),
    ('v1.09', 901, 'Single', '11'),
    ('v1.09', 902, 'Single', '18'),
    ('v1.09', 903, 'Single', '18'),
    ('v1.09', 904, 'Single', '21'),
    ('v1.09', 905, 'Single', '17'),
    ('v1.09', 906, 'Single', '20'),
    ('v1.09', 907, 'Double', '19'),
    ('v1.09', 908, 'Double', '17'),
    ('v1.09', 909, 'Single', '16'),
    ('v1.09', 910, 'Single', '17'),
    ('v1.09', 911, 'Double', '16'),
    ('v1.09', 912, 'Double', '19'),
    ('v1.09', 913, 'Single', '20'),
    ('v1.09', 914, 'Single', '13'),
    ('v1.09', 915, 'Single', '20'),
    ('v1.09', 916, 'Double', '17'),
    ('v1.09', 917, 'Double', '21'),
    ('v1.09', 918, 'Single', '08'),
    ('v1.09', 919, 'Single', '19'),
    ('v1.09', 920, 'Single', '14'),
    ('v1.09', 921, 'Double', '14'),
    ('v1.09', 922, 'Double', '21'),
    ('v1.09', 923, 'Single Performance', '15'),
    ('v1.09', 924, 'Single', '20'),
    ('v1.09', 925, 'Double', '13'),
    ('v1.09', 926, 'Double', '10'),
    ('v1.09', 927, 'Double', '17'),
    ('v1.09', 928, 'Single', '06'),
    ('v1.09', 929, 'Single', '09'),
    ('v1.09', 930, 'Single', '16'),
    ('v1.09', 931, 'Single', '18'),
    ('v1.09', 932, 'Double', '17'),
    ('v1.09', 933, 'Double', '20'),
    ('v1.09', 934, 'Single', '16'),
    ('v1.09', 935, 'Single', '18'),
    ('v1.09', 936, 'Single', '14'),
    ('v1.09', 937, 'Single', '20'),
    ('v1.09', 938, 'Double', '16'),
    ('v1.09', 939, 'Double', '19'),
    ('v1.09', 940, 'Single', '15'),
    ('v1.09', 941, 'Single', '16'),
    ('v1.09', 942, 'Double', '17'),
    ('v1.09', 943, 'Double', '18'),
    ('v1.09', 944, 'Single', '08'),
    ('v1.09', 945, 'Single', '16'),
    ('v1.09', 946, 'Single', '13'),
    ('v1.09', 947, 'Single', '21'),
    ('v1.09', 948, 'Single', '23'),
    ('v1.09', 949, 'Double', '19'),
    ('v1.09', 950, 'Double', '22'),
    ('v1.09', 951, 'Single', '08'),
    ('v1.09', 952, 'Single', '16'),
    ('v1.09', 953, 'Single', '09'),
    ('v1.09', 954, 'Single', '15'),
    ('v1.09', 955, 'Double', '18'),
    ('v1.09', 956, 'Double', '20'),
    ('v1.09', 957, 'Double', '09'),
    ('v1.09', 958, 'Double', '18'),
    ('v1.09', 959, 'Single', '02'),
    ('v1.09', 960, 'Single', '04'),
    ('v1.09', 961, 'Single', '07'),
    ('v1.09', 962, 'Single', '16'),
    ('v1.09', 963, 'Routine', '20'),
    ('v1.09', 964, 'Double', '14'),
    ('v1.09', 965, 'Double', '23'),
    ('v1.09', 966, 'Single', '13'),
    ('v1.09', 967, 'Single', '19'),
    ('v1.09', 968, 'Single', '22'),
    ('v1.09', 982, 'Single', '18'),
    ('v1.09', 983, 'Double', '16'),
    ('v1.09', 990, 'Single', '04'),
    ('v1.09', 991, 'Single', '07'),
    ('v1.09', 992, 'Single', '12'),
    ('v1.09', 993, 'Single', '18'),
    ('v1.09', 994, 'Single', '22'),
    ('v1.09', 995, 'Single', '23'),
    ('v1.09', 996, 'Double', '20'),
    ('v1.09', 997, 'Double', '24'),
    ('v1.09', 998, 'Double', '26'),
    ('v1.09', 1033, 'Single', '04'),
    ('v1.09', 1034, 'Single', '07'),
    ('v1.09', 1035, 'Single', '10'),
    ('v1.09', 1036, 'Single', '16'),
    ('v1.09', 1037, 'Single', '18'),
    ('v1.09', 1038, 'Single', '20'),
    ('v1.09', 1039, 'Double', '12'),
    ('v1.09', 1040, 'Double', '18'),
    ('v1.09', 1041, 'Double', '20'),
    ('v1.09', 1042, 'Single Performance', '02'),
    ('v1.09', 1043, 'Double Performance', '03'),
    ('v1.09', 1044, 'Double Performance', '03'),
    ('v1.09', 1045, 'Routine', '15'),
    ('v1.09', 1046, 'Single Performance', '02'),
    ('v1.09', 1047, 'Double', '04'),
    ('v1.09', 1048, 'Double', '18'),
    ('v1.09', 1049, 'Single', '01'),
    ('v1.09', 1050, 'Single', '05'),
    ('v1.09', 1051, 'Single', '08'),
    ('v1.09', 1052, 'Single', '17'),
    ('v1.09', 1053, 'Single', '20'),
    ('v1.09', 1054, 'Single', '04'),
    ('v1.09', 1055, 'Single', '06'),
    ('v1.09', 1056, 'Single', '08'),
    ('v1.09', 1057, 'Single', '17'),
    ('v1.09', 1058, 'Single', '18'),
    ('v1.09', 1059, 'Double', '09'),
    ('v1.09', 1060, 'Double', '17'),
    ('v1.09', 1061, 'Single Performance', '02'),
    ('v1.09', 1062, 'Routine', '17'),
    ('v1.09', 1063, 'Double', '13'),
    ('v1.09', 1064, 'Double', '21'),
    ('v1.09', 1065, 'Single', '04'),
    ('v1.09', 1066, 'Single', '06'),
    ('v1.09', 1067, 'Single', '09'),
    ('v1.09', 1068, 'Single', '12'),
    ('v1.09', 1069, 'Single', '20'),
    ('v1.09', 1070, 'Single', '03'),
    ('v1.09', 1071, 'Single', '05'),
    ('v1.09', 1072, 'Single', '09'),
    ('v1.09', 1073, 'Single', '17'),
    ('v1.09', 1074, 'Single', '20'),
    ('v1.09', 1075, 'Double', '10'),
    ('v1.09', 1076, 'Double', '18'),
    ('v1.09', 1077, 'Single Performance', '02'),
    ('v1.09', 1078, 'Double Performance', '03'),
    ('v1.09', 1079, 'Single', '15'),
    ('v1.09', 1080, 'Single', '20'),
    ('v1.09', 1081, 'Single', '25'),
    ('v1.09', 1082, 'Double', '27'),
    ('v1.09', 1083, 'Double', '18'),
    ('v1.09', 1084, 'Single', '19'),
    ('v1.09', 1085, 'Single', '18'),
    ('v1.09', 1090, 'Single', '21'),
    ('v1.09', 1091, 'Double', '20'),
    ('v1.09', 1092, 'Double', '19'),
    ('v1.09', 1093, 'Single', '18'),
    ('v1.09', 1094, 'Single', '18'),
    ('v1.09', 1095, 'Double', '17'),
    ('v1.09', 1096, 'Double', '16'),
    ('v1.09', 1097, 'Double', '22'),
    ('v1.09', 1098, 'Single', '03'),
    ('v1.09', 1099, 'Single', '06'),
    ('v1.09', 1100, 'Single', '10'),
    ('v1.09', 1101, 'Single', '17'),
    ('v1.09', 1102, 'Single Performance', '02'),
    ('v1.09', 1114, 'Double', '09'),
    ('v1.09', 1115, 'Double', '15'),
    ('v1.09', 1116, 'Double', '23'),
    ('v1.09', 1117, 'Single', '04'),
    ('v1.09', 1118, 'Single', '06'),
    ('v1.09', 1119, 'Single', '08'),
    ('v1.09', 1120, 'Single', '14'),
    ('v1.09', 1121, 'Single', '16'),
    ('v1.09', 1122, 'Single Performance', '01'),
    ('v1.09', 1123, 'Double Performance', '04'),
    ('v1.09', 1124, 'Routine', '14'),
    ('v1.09', 1132, 'Single', '04'),
    ('v1.09', 1133, 'Single', '06'),
    ('v1.09', 1134, 'Single', '08'),
    ('v1.09', 1135, 'Single', '18'),
    ('v1.09', 1136, 'Double', '10'),
    ('v1.09', 1137, 'Double', '18'),
    ('v1.09', 1138, 'Double Performance', '03'),
    ('v1.09', 1139, 'Double', '17'),
    ('v1.09', 1140, 'Double', '26'),
    ('v1.09', 1141, 'Single', '04'),
    ('v1.09', 1142, 'Single', '06'),
    ('v1.09', 1143, 'Single', '11'),
    ('v1.09', 1144, 'Single', '17'),
    ('v1.09', 1145, 'Single', '23'),
    ('v1.09', 1146, 'Single', '24'),
    ('v1.09', 1147, 'Single', '19'),
    ('v1.09', 1148, 'Double', '19'),
    ('v1.09', 1151, 'Single', '22'),
    ('v1.09', 1152, 'Double', '22'),
    ('v1.09', 1153, 'Double', '20'),
    ('v1.09', 1154, 'Double', '23'),
    ('v1.09', 1155, 'Single', '03'),
    ('v1.09', 1156, 'Single', '07'),
    ('v1.09', 1157, 'Single', '12'),
    ('v1.09', 1158, 'Single', '17'),
    ('v1.09', 1159, 'Single', '20'),
    ('v1.09', 1160, 'Single', '04'),
    ('v1.09', 1161, 'Single', '07'),
    ('v1.09', 1162, 'Single', '09'),
    ('v1.09', 1163, 'Single', '18'),
    ('v1.09', 1165, 'Double', '12'),
    ('v1.09', 1166, 'Double', '20'),
    ('v1.09', 1167, 'Double', '23'),
    ('v1.09', 1168, 'Single Performance', '02'),
    ('v1.09', 1169, 'Single Performance', '01'),
    ('v1.09', 1170, 'Double Performance', '06'),
    ('v1.09', 1171, 'Double', '09'),
    ('v1.09', 1172, 'Double', '18'),
    ('v1.09', 1173, 'Double', '23'),
    ('v1.09', 1174, 'Single', '04'),
    ('v1.09', 1175, 'Single', '07'),
    ('v1.09', 1176, 'Single', '11'),
    ('v1.09', 1177, 'Single', '17'),
    ('v1.09', 1179, 'Single', '03'),
    ('v1.09', 1180, 'Single', '06'),
    ('v1.09', 1181, 'Single', '09'),
    ('v1.09', 1182, 'Single', '17'),
    ('v1.09', 1183, 'Double', '11'),
    ('v1.09', 1184, 'Double', '20'),
    ('v1.09', 1185, 'Single Performance', '02'),
    ('v1.09', 1186, 'Double Performance', '06'),
    ('v1.09', 1187, 'Double Performance', '03'),
    ('v1.09', 1188, 'Single Performance', '01'),
    ('v1.09', 1189, 'Double', '12'),
    ('v1.09', 1190, 'Double', '17'),
    ('v1.09', 1191, 'Single', '04'),
    ('v1.09', 1192, 'Single', '06'),
    ('v1.09', 1193, 'Single', '09'),
    ('v1.09', 1194, 'Single', '16'),
    ('v1.09', 1195, 'Single', '04'),
    ('v1.09', 1196, 'Single', '07'),
    ('v1.09', 1197, 'Single', '10'),
    ('v1.09', 1198, 'Single', '18'),
    ('v1.09', 1199, 'Single', '20'),
    ('v1.09', 1200, 'Double', '13'),
    ('v1.09', 1201, 'Double', '19'),
    ('v1.09', 1202, 'Double', '24'),
    ('v1.09', 1203, 'Single Performance', '02'),
    ('v1.09', 1204, 'Double Performance', '03'),
    ('v1.09', 1205, 'Double', '18'),
    ('v1.09', 1206, 'Single', '16'),
    ('v1.09', 1207, 'Single', '02'),
    ('v1.09', 1208, 'Single', '05'),
    ('v1.09', 1209, 'Single', '09'),
    ('v1.09', 1210, 'Single', '15'),
    ('v1.09', 1211, 'Double', '11'),
    ('v1.09', 1212, 'Double', '17'),
    ('v1.09', 1213, 'Single Performance', '03'),
    ('v1.09', 1214, 'Double Performance', '04'),
    ('v1.09', 1553, 'Double', '12'),
    ('v1.09', 1554, 'Double', '18'),
    ('v1.09', 1555, 'Single', '03'),
    ('v1.09', 1556, 'Single', '06'),
    ('v1.09', 1557, 'Single', '11'),
    ('v1.09', 1558, 'Single', '16'),
    ('v1.09', 1559, 'Single', '03'),
    ('v1.09', 1560, 'Single', '05'),
    ('v1.09', 1561, 'Single', '09'),
    ('v1.09', 1568, 'Single', '01'),
    ('v1.09', 1569, 'Single', '03'),
    ('v1.09', 1570, 'Single', '05'),
    ('v1.09', 1575, 'Single', '04'),
    ('v1.09', 1576, 'Single', '07'),
    ('v1.09', 1577, 'Single', '11'),
    ('v1.09', 1579, 'Single', '02'),
    ('v1.09', 1580, 'Single', '05'),
    ('v1.09', 1581, 'Single', '09'),
    ('v1.09', 1587, 'Single', '03'),
    ('v1.09', 1588, 'Single', '06'),
    ('v1.09', 1589, 'Single', '09'),
    ('v1.09', 1594, 'Single', '03'),
    ('v1.09', 1595, 'Single', '07'),
    ('v1.09', 1596, 'Single', '11'),
    ('v1.09', 1618, 'Single', '02'),
    ('v1.09', 1619, 'Single', '05'),
    ('v1.09', 1620, 'Single', '09'),
    ('v1.09', 1635, 'Single', '02'),
    ('v1.09', 1636, 'Single', '05'),
    ('v1.09', 1637, 'Single', '08'),
    ('v1.09', 1643, 'Single', '03'),
    ('v1.09', 1644, 'Single', '05'),
    ('v1.09', 1645, 'Single', '12'),
    ('v1.09', 2107, 'Single', '09'),
    ('v1.09', 2108, 'Single', '14'),
    ('v1.09', 2109, 'Double', '16'),
    ('v1.09', 2112, 'Single', '02'),
    ('v1.09', 2113, 'Single', '05'),
    ('v1.09', 2114, 'Single', '08'),
    ('v1.09', 2115, 'Single', '13'),
    ('v1.09', 2116, 'Single', '17'),
    ('v1.09', 2117, 'Double', '06'),
    ('v1.09', 2118, 'Double', '14'),
    ('v1.09', 2119, 'Single Performance', '03'),
    ('v1.09', 2120, 'Double Performance', '05'),
    ('v1.09', 2139, 'Single', '12'),
    ('v1.09', 2215, 'Single', '14'),
    ('v1.09', 2250, 'Single', '17'),
    ('v1.09', 2251, 'Double', '17'),
    ('v1.09', 2319, 'Single', '02'),
    ('v1.09', 2320, 'Single', '04'),
    ('v1.09', 2321, 'Single', '05'),
    ('v1.09', 2322, 'Single', '15'),
    ('v1.09', 2323, 'Single', '08'),
    ('v1.09', 2324, 'Double', '19'),
    ('v1.09', 2325, 'Single Performance', '02'),
    ('v1.09', 2326, 'Double Performance', '06'),
    ('v1.09', 2327, 'Double Performance', '03'),
    ('v1.09', 2378, 'Single', '14'),
    ('v1.09', 2379, 'Single', '07'),
    ('v1.09', 2380, 'Double', '14'),
    ('v1.09', 2381, 'Single Performance', '02'),
    ('v1.09', 2382, 'Double Performance', '06'),
    ('v1.09', 2401, 'Single', '17'),
    ('v1.09', 2402, 'Single', '06'),
    ('v1.09', 2403, 'Double', '20'),
    ('v1.09', 2404, 'Double', '11'),
    ('v1.09', 2405, 'Single', '17'),
    ('v1.09', 2406, 'Single', '07'),
    ('v1.09', 2407, 'Double', '17'),
    ('v1.09', 2433, 'Single', '15'),
    ('v1.09', 2434, 'Single', '08'),
    ('v1.09', 2435, 'Double', '11'),
    ('v1.09', 2464, 'Single', '13'),
    ('v1.09', 2465, 'Single', '07'),
    ('v1.09', 2466, 'Single', '04'),
    ('v1.09', 2467, 'Double', '15'),
    ('v1.09', 2468, 'Double', '08'),
    ('v1.09', 2503, 'Single', '18'),
    ('v1.09', 2505, 'Double', '19'),
    ('v1.09', 2574, 'Double', '26'),
    ('v1.09', 2974, 'Single', '02'),
    ('v1.09', 2975, 'Single', '07'),
    ('v1.09', 2976, 'Single', '14'),
    ('v1.09', 2977, 'Double', '07'),
    ('v1.09', 2983, 'Double', '06'),
    ('v1.09', 2988, 'Single', '06'),
    ('v1.09', 3003, 'Double', '08'),
    ('v1.09', 3012, 'Single', '02'),
    ('v1.09', 3026, 'Double', '06'),
    ('v1.09', 3036, 'Single', '06'),
    ('v1.09', 3046, 'Double', '15'),
    ('v1.09', 3047, 'Double', '06'),
    ('v1.09', 3048, 'Single', '02'),
    ('v1.09', 3050, 'Single', '06'),
    ('v1.09', 3055, 'Double', '08'),
    ('v1.09', 3058, 'Double', '22'),
    ('v1.09', 3066, 'Double', '10'),
    ('v1.09', 3071, 'Single', '06'),
    ('v1.09', 3111, 'Double', '16'),
    ('v1.09', 3113, 'Routine', '15'),
    ('v1.09', 3127, 'Single', '01'),
    ('v1.09', 3131, 'Single', '01'),
    ('v1.09', 3132, 'Single', '03'),
    -- Archived rating only; #3143 is not in the v1.09 availability list.
    -- https://pumpout.anyhowstep.com/charts/3143
    ('v1.09', 3143, 'Double', '16'),
    ('v1.09', 3145, 'Half-Double', '11'),
    ('v1.09', 3146, 'Single', '18'),
    ('v1.09', 3148, 'Single', '04'),
    ('v1.09', 3149, 'Single', '01'),
    ('v1.09', 3150, 'Routine', '15'),
    ('v1.09', 3151, 'Single', '18'),
    ('v1.09', 3152, 'Single', '01'),
    ('v1.09', 3153, 'Double', '11'),
    ('v1.09', 3154, 'Single', '14'),
    ('v1.09', 3155, 'Single', '10'),
    ('v1.09', 3156, 'Double', '25'),
    ('v1.09', 3157, 'Routine', '16'),
    ('v1.09', 3160, 'Double', '19'),
    ('v1.09', 3161, 'Double', '18'),
    ('v1.09', 3187, 'Half-Double', '09'),
    ('v1.09', 3188, 'Half-Double', '08'),
    ('v1.09', 3189, 'Single', '04'),
    ('v1.09', 3190, 'Half-Double', '07'),
    ('v1.09', 3191, 'Double', '15'),
    ('v1.09', 3192, 'Double', '17'),
    ('v1.09', 3194, 'Half-Double', '05'),
    ('v1.09', 3196, 'Single', '04'),
    ('v1.09', 3197, 'Half-Double', '08'),
    ('v1.09', 3198, 'Double Performance', '08'),
    ('v1.09', 3199, 'Half-Double', '02'),
    ('v1.09', 3200, 'Single', '03'),
    ('v1.09', 3201, 'Single', '04'),
    ('v1.09', 3202, 'Half-Double', '06'),
    ('v1.09', 3206, 'Single', '15'),
    ('v1.09', 3207, 'Half-Double', '02'),
    ('v1.09', 3208, 'Double Performance', '07'),
    ('v1.09', 3209, 'Half-Double', '07'),
    ('v1.09', 3210, 'Single', '03'),
    ('v1.09', 3211, 'Single', '09'),
    ('v1.09', 3212, 'Half-Double', '04'),
    ('v1.09', 3213, 'Double', '13'),
    ('v1.09', 3214, 'Double', '13'),
    ('v1.09', 3215, 'Half-Double', '06'),
    ('v1.09', 3216, 'Single Performance', '02'),
    ('v1.09', 3217, 'Single', '03'),
    ('v1.09', 3218, 'Single', '08'),
    ('v1.09', 3219, 'Half-Double', '05'),
    ('v1.09', 3220, 'Double Performance', '06'),
    ('v1.09', 3221, 'Double', '13'),
    ('v1.09', 3222, 'Half-Double', '09'),
    ('v1.09', 3223, 'Single', '05'),
    ('v1.09', 3224, 'Half-Double', '10'),
    ('v1.09', 3225, 'Half-Double', '09'),
    ('v1.09', 3227, 'Single', '05'),
    ('v1.09', 3252, 'Double', '21'),
    ('v1.09', 3253, 'Single', '06'),
    ('v1.09', 3254, 'Single', '04'),
    ('v1.09', 3255, 'Single', '01'),
    ('v1.09', 3256, 'Half-Double', '14'),
    ('v1.09', 3257, 'Double', '17'),
    ('v1.09', 3258, 'Double', '19'),
    ('v1.09', 3518, 'Single', '03'),
    ('v1.09', 3519, 'Routine', '17'),
    ('v1.09', 3521, 'Routine', '21'),
    ('v1.09', 3522, 'Double Performance', '07'),
    ('v1.09', 3523, 'Single', '02'),
    ('v1.09', 3524, 'Single', '04'),
    ('v1.09', 3525, 'Double', '20'),
    ('v1.09', 3526, 'Single', '18'),
    ('v1.09', 3527, 'Single', '03'),
    ('v1.09', 3529, 'Single', '12'),
    ('v1.09', 3531, 'Double Performance', '11'),
    ('v1.09', 3532, 'Double', '11'),
    ('v1.09', 3533, 'Single', '05'),
    ('v1.09', 3534, 'Double', '09'),
    ('v1.09', 3539, 'Single', '08'),
    ('v1.09', 3540, 'Double', '10'),
    ('v1.09', 3541, 'Double', '19'),
    ('v1.09', 3542, 'Single', '18'),
    ('v1.09', 3543, 'Single', '19'),
    ('v1.09', 3544, 'Single', '03'),
    ('v1.09', 3545, 'Single', '14'),
    ('v1.09', 3546, 'Single', '19'),
    ('v1.09', 3547, 'Single', '20'),
    ('v1.09', 3548, 'Double', '21'),
    ('v1.09', 3550, 'Routine', '16'),
    ('v1.09', 3551, 'Double', '21'),
    ('v1.09', 3552, 'Single', '20'),
    ('v1.09', 3553, 'Single', '04'),
    ('v1.09', 3554, 'Single', '04'),
    ('v1.09', 3555, 'Double', '18'),
    ('v1.09', 3556, 'Double', '22'),
    ('v1.09', 3557, 'Single', '01'),
    ('v1.09', 3558, 'Double', '19'),
    ('v1.09', 3559, 'Double', '27'),
    ('v1.09', 3561, 'Single', '01'),
    ('v1.09', 3565, 'Single', '18'),
    ('v1.09', 3566, 'Double', '09'),
    ('v1.09', 3569, 'Routine', '12'),
    ('v1.09', 3570, 'Half-Double', '19'),
    ('v1.09', 3571, 'Double', '10'),
    ('v1.09', 3572, 'Routine', '20'),
    ('v1.09', 3573, 'Single', '16'),
    ('v1.09', 3578, 'Single', '17'),
    ('v1.09', 3579, 'Double', '20'),
    ('v1.09', 3581, 'Routine', '13'),
    ('v1.09', 3582, 'Single', '15'),
    ('v1.09', 3583, 'Single', '11'),
    ('v1.09', 3584, 'Single', '12'),
    ('v1.09', 3585, 'Single', '13'),
    ('v1.09', 3586, 'Single', '14'),
    ('v1.09', 3587, 'Double', '22'),
    ('v1.09', 3589, 'Routine', '16'),
    ('v1.09', 3592, 'Single', '12'),
    ('v1.09', 3593, 'Double', '19'),
    ('v1.09', 3595, 'Double', '19'),
    ('v1.09', 3596, 'Single', '19'),
    ('v1.09', 3598, 'Single', '18'),
    ('v1.09', 3622, 'Routine', '07'),
    ('v1.09', 3651, 'Single', '18'),
    ('v1.09', 3652, 'Double', '18'),
    ('v1.09', 3694, 'Routine', '14'),
    ('v1.09', 3726, 'Single', '02'),
    ('v1.09', 3727, 'Single', '06'),
    ('v1.09', 3728, 'Single', '10'),
    ('v1.09', 3729, 'Single', '15'),
    ('v1.09', 3730, 'Double', '10'),
    ('v1.09', 3731, 'Double', '15'),
    ('v1.09', 3732, 'Half-Double', '15'),
    ('v1.09', 3734, 'Single', '01'),
    ('v1.09', 3735, 'Single', '02'),
    ('v1.09', 3736, 'Single', '08'),
    ('v1.09', 3737, 'Single', '11'),
    ('v1.09', 3738, 'Double', '02'),
    ('v1.09', 3739, 'Double', '14'),
    ('v1.09', 3740, 'Half-Double', '10'),
    ('v1.09', 3741, 'Single', '02'),
    ('v1.09', 3742, 'Single', '05'),
    ('v1.09', 3743, 'Single', '09'),
    ('v1.09', 3744, 'Single', '12'),
    ('v1.09', 3745, 'Double', '09'),
    ('v1.09', 3746, 'Double', '15'),
    ('v1.09', 3747, 'Half-Double', '15'),
    ('v1.09', 3749, 'Single', '02'),
    ('v1.09', 3750, 'Single', '09'),
    ('v1.09', 3751, 'Single', '11'),
    ('v1.09', 3752, 'Single', '14'),
    ('v1.09', 3753, 'Double', '11'),
    ('v1.09', 3754, 'Double', '17'),
    ('v1.09', 3755, 'Half-Double', '09'),
    ('v1.09', 3756, 'Double', '12'),
    ('v1.09', 3757, 'Double', '18'),
    ('v1.09', 3758, 'Half-Double', '12'),
    ('v1.09', 3759, 'Single', '02'),
    ('v1.09', 3760, 'Single', '04'),
    ('v1.09', 3761, 'Single', '09'),
    ('v1.09', 3762, 'Single', '14'),
    ('v1.09', 3763, 'Single', '25'),
    ('v1.09', 3764, 'Single', '21'),
    ('v1.09', 3765, 'Double', '22'),
    ('v1.09', 3766, 'Single', '03'),
    ('v1.09', 3767, 'Single', '10'),
    ('v1.09', 3768, 'Single', '16'),
    ('v1.09', 3769, 'Single', '22'),
    ('v1.09', 3771, 'Double', '23'),
    ('v1.09', 3774, 'Single', '02'),
    ('v1.09', 3775, 'Single', '04'),
    ('v1.09', 3776, 'Single', '07'),
    ('v1.09', 3777, 'Single', '15'),
    ('v1.09', 3778, 'Double', '12'),
    ('v1.09', 3779, 'Double', '17'),
    ('v1.09', 3780, 'Routine', '09'),
    ('v1.09', 3781, 'Single', '02'),
    ('v1.09', 3782, 'Single', '05'),
    ('v1.09', 3783, 'Single', '09'),
    ('v1.09', 3784, 'Single', '13'),
    ('v1.09', 3785, 'Half-Double', '10'),
    ('v1.09', 3786, 'Double', '10'),
    ('v1.09', 3787, 'Double', '15'),
    ('v1.09', 3796, 'Single', '08'),
    ('v1.09', 3797, 'Single', '16'),
    ('v1.09', 3798, 'Double', '08'),
    ('v1.09', 3799, 'Double', '19'),
    ('v1.09', 3800, 'Half-Double', '09'),
    ('v1.09', 3801, 'Routine', '13'),
    ('v1.09', 3802, 'Single', '02'),
    ('v1.09', 3803, 'Single', '06'),
    ('v1.09', 3804, 'Single', '10'),
    ('v1.09', 3805, 'Single', '13'),
    ('v1.09', 3806, 'Double', '08'),
    ('v1.09', 3807, 'Double', '15'),
    ('v1.09', 3808, 'Half-Double', '07'),
    ('v1.09', 3809, 'Routine', '07'),
    ('v1.09', 3810, 'Single', '01'),
    ('v1.09', 3811, 'Single', '04'),
    ('v1.09', 3812, 'Single', '07'),
    ('v1.09', 3813, 'Single', '14'),
    ('v1.09', 3814, 'Double', '09'),
    ('v1.09', 3815, 'Double', '14'),
    ('v1.09', 3816, 'Routine', '06'),
    ('v1.09', 3817, 'Single', '02'),
    ('v1.09', 3818, 'Single', '08'),
    ('v1.09', 3819, 'Single', '12'),
    ('v1.09', 3820, 'Single', '22'),
    ('v1.09', 3821, 'Double', '15'),
    ('v1.09', 3822, 'Double', '24'),
    ('v1.09', 3823, 'Routine', '17'),
    ('v1.09', 3824, 'Double', '16'),
    ('v1.09', 3825, 'Single', '02'),
    ('v1.09', 3826, 'Single', '05'),
    ('v1.09', 3827, 'Single', '09'),
    ('v1.09', 3828, 'Single', '15'),
    ('v1.09', 3829, 'Double', '08'),
    ('v1.09', 3830, 'Double', '15'),
    ('v1.09', 3831, 'Half-Double', '02'),
    ('v1.09', 3832, 'Single', '16'),
    ('v1.09', 3833, 'Single', '02'),
    ('v1.09', 3834, 'Single', '05'),
    ('v1.09', 3835, 'Single', '10'),
    ('v1.09', 3836, 'Single', '14'),
    ('v1.09', 3837, 'Double', '09'),
    ('v1.09', 3838, 'Double', '15'),
    ('v1.09', 3839, 'Half-Double', '12'),
    ('v1.09', 3840, 'Routine', '10'),
    ('v1.09', 3841, 'Single', '02'),
    ('v1.09', 3842, 'Single', '05'),
    ('v1.09', 3843, 'Single', '07'),
    ('v1.09', 3844, 'Single', '13'),
    ('v1.09', 3845, 'Double', '04'),
    ('v1.09', 3846, 'Double', '14'),
    ('v1.09', 3847, 'Single', '02'),
    ('v1.09', 3848, 'Single', '04'),
    ('v1.09', 3849, 'Single', '08'),
    ('v1.09', 3850, 'Single', '16'),
    ('v1.09', 3851, 'Double', '05'),
    ('v1.09', 3852, 'Double', '18'),
    ('v1.09', 3853, 'Single', '02'),
    ('v1.09', 3854, 'Single', '05'),
    ('v1.09', 3855, 'Single', '08'),
    ('v1.09', 3856, 'Single', '17'),
    ('v1.09', 3857, 'Double', '05'),
    ('v1.09', 3858, 'Double', '13'),
    ('v1.09', 3859, 'Routine', '14'),
    ('v1.09', 3860, 'Single', '02'),
    ('v1.09', 3861, 'Single', '12'),
    ('v1.09', 3862, 'Single', '15'),
    ('v1.09', 3863, 'Single', '21'),
    ('v1.09', 3864, 'Double', '13'),
    ('v1.09', 3865, 'Double', '27'),
    ('v1.09', 3866, 'Double', '11'),
    ('v1.09', 3867, 'Single', '01'),
    ('v1.09', 3868, 'Single', '03'),
    ('v1.09', 3869, 'Single', '08'),
    ('v1.09', 3870, 'Single', '14'),
    ('v1.09', 3871, 'Double', '08'),
    ('v1.09', 3872, 'Double', '15'),
    ('v1.09', 3873, 'Half-Double', '05'),
    ('v1.09', 3874, 'Single', '02'),
    ('v1.09', 3875, 'Single', '08'),
    ('v1.09', 3876, 'Single', '12'),
    ('v1.09', 3877, 'Single', '14'),
    ('v1.09', 3878, 'Double', '08'),
    ('v1.09', 3879, 'Double', '13'),
    ('v1.09', 3880, 'Half-Double', '14'),
    ('v1.09', 3881, 'Routine', '07'),
    ('v1.09', 3882, 'Single', '10'),
    ('v1.09', 3883, 'Single', '15'),
    ('v1.09', 3884, 'Double', '08'),
    ('v1.09', 3885, 'Double', '16'),
    ('v1.09', 3886, 'Half-Double', '14'),
    ('v1.09', 3887, 'Routine', '15'),
    ('v1.09', 3888, 'Single', '02'),
    ('v1.09', 3889, 'Single', '06'),
    ('v1.09', 3890, 'Single', '12'),
    ('v1.09', 3891, 'Single', '18'),
    ('v1.09', 3893, 'Double', '08'),
    ('v1.09', 3894, 'Double', '20'),
    ('v1.09', 3895, 'Half-Double', '13'),
    ('v1.09', 3896, 'Single', '02'),
    ('v1.09', 3897, 'Single', '05'),
    ('v1.09', 3898, 'Single', '09'),
    ('v1.09', 3899, 'Single', '15'),
    ('v1.09', 3900, 'Double', '10'),
    ('v1.09', 3901, 'Double', '19'),
    ('v1.09', 3902, 'Half-Double', '12'),
    ('v1.09', 3903, 'Routine', '19'),
    ('v1.09', 3904, 'Single', '02'),
    ('v1.09', 3905, 'Single', '06'),
    ('v1.09', 3906, 'Single', '14'),
    ('v1.09', 3907, 'Single', '22'),
    ('v1.09', 3908, 'Half-Double', '23'),
    ('v1.09', 3909, 'Double', '13'),
    ('v1.09', 3910, 'Double', '24'),
    ('v1.09', 3911, 'Single', '02'),
    ('v1.09', 3912, 'Single', '06'),
    ('v1.09', 3913, 'Single', '09'),
    ('v1.09', 3914, 'Single', '17'),
    ('v1.09', 3915, 'Double', '08'),
    ('v1.09', 3916, 'Double', '18'),
    ('v1.09', 3918, 'Single', '01'),
    ('v1.09', 3919, 'Single', '04'),
    ('v1.09', 3920, 'Single', '08'),
    ('v1.09', 3921, 'Single', '11'),
    ('v1.09', 3922, 'Half-Double', '08'),
    ('v1.09', 3923, 'Double', '07'),
    ('v1.09', 3924, 'Double', '16'),
    ('v1.09', 3925, 'Single', '01'),
    ('v1.09', 3926, 'Single', '03'),
    ('v1.09', 3927, 'Single', '07'),
    ('v1.09', 3928, 'Single', '10'),
    ('v1.09', 3929, 'Double', '06'),
    ('v1.09', 3930, 'Double', '15'),
    ('v1.09', 3931, 'Single', '14'),
    ('v1.09', 3932, 'Single', '02'),
    ('v1.09', 3933, 'Single', '06'),
    ('v1.09', 3934, 'Single', '10'),
    ('v1.09', 3935, 'Single', '13'),
    ('v1.09', 3936, 'Double', '05'),
    ('v1.09', 3937, 'Double', '16'),
    ('v1.09', 3938, 'Half-Double', '15'),
    ('v1.09', 3939, 'Routine', '15'),
    ('v1.09', 3940, 'Single', '02'),
    ('v1.09', 3941, 'Single', '04'),
    ('v1.09', 3942, 'Single', '07'),
    ('v1.09', 3943, 'Single', '12'),
    ('v1.09', 3944, 'Double', '09'),
    ('v1.09', 3945, 'Double', '12'),
    ('v1.09', 3946, 'Routine', '05'),
    ('v1.09', 3947, 'Single', '02'),
    ('v1.09', 3948, 'Single', '05'),
    ('v1.09', 3949, 'Single', '08'),
    ('v1.09', 3950, 'Single', '13'),
    ('v1.09', 3951, 'Double', '04'),
    ('v1.09', 3952, 'Double', '15'),
    ('v1.09', 3953, 'Single', '17'),
    ('v1.09', 3954, 'Double', '17'),
    ('v1.09', 3955, 'Half-Double', '16'),
    ('v1.09', 3956, 'Single', '02'),
    ('v1.09', 3957, 'Single', '04'),
    ('v1.09', 3958, 'Single', '06'),
    ('v1.09', 3959, 'Single', '11'),
    ('v1.09', 3960, 'Double', '07'),
    ('v1.09', 3961, 'Double', '18'),
    ('v1.09', 3962, 'Single', '03'),
    ('v1.09', 3963, 'Single', '04'),
    ('v1.09', 3964, 'Single', '10'),
    ('v1.09', 3965, 'Single', '14'),
    ('v1.09', 3966, 'Double', '09'),
    ('v1.09', 3967, 'Double', '15'),
    ('v1.09', 3968, 'Half-Double', '15'),
    ('v1.09', 3969, 'Single', '18'),
    ('v1.09', 3970, 'Routine', '15'),
    ('v1.09', 3971, 'Double', '21'),
    ('v1.09', 3973, 'Single', '04'),
    ('v1.09', 3974, 'Single', '08'),
    ('v1.09', 3975, 'Single', '13'),
    ('v1.09', 3976, 'Double', '08'),
    ('v1.09', 3977, 'Double', '14'),
    ('v1.09', 3978, 'Routine', '05'),
    ('v1.09', 3979, 'Single', '03'),
    ('v1.09', 3980, 'Single', '06'),
    ('v1.09', 3981, 'Single', '09'),
    ('v1.09', 3982, 'Single', '14'),
    ('v1.09', 3983, 'Double', '11'),
    ('v1.09', 3984, 'Double', '15'),
    ('v1.09', 3985, 'Routine', '16'),
    ('v1.09', 3986, 'Single', '02'),
    ('v1.09', 3987, 'Single', '09'),
    ('v1.09', 3988, 'Single', '13'),
    ('v1.09', 3989, 'Single', '15'),
    ('v1.09', 3990, 'Double', '12'),
    ('v1.09', 3991, 'Double', '20'),
    ('v1.09', 3992, 'Single', '02'),
    ('v1.09', 3993, 'Single', '06'),
    ('v1.09', 3994, 'Single', '10'),
    ('v1.09', 3995, 'Single', '15'),
    ('v1.09', 3996, 'Double', '11'),
    ('v1.09', 3997, 'Double', '15'),
    ('v1.09', 3998, 'Half-Double', '10'),
    ('v1.09', 3999, 'Single', '02'),
    ('v1.09', 4000, 'Single', '06'),
    ('v1.09', 4001, 'Single', '08'),
    ('v1.09', 4002, 'Single', '19'),
    ('v1.09', 4003, 'Double', '11'),
    ('v1.09', 4004, 'Double', '22'),
    ('v1.09', 4005, 'Single', '02'),
    ('v1.09', 4006, 'Single', '05'),
    ('v1.09', 4007, 'Single', '07'),
    ('v1.09', 4008, 'Single', '12'),
    ('v1.09', 4009, 'Double', '10'),
    ('v1.09', 4010, 'Double', '14'),
    ('v1.09', 4011, 'Single', '05'),
    ('v1.09', 4012, 'Single', '08'),
    ('v1.09', 4013, 'Single', '17'),
    ('v1.09', 4014, 'Double', '04'),
    ('v1.09', 4015, 'Double', '13'),
    ('v1.09', 4016, 'Routine', '13'),
    ('v1.09', 4017, 'Half-Double', '10'),
    ('v1.09', 4018, 'Single', '02'),
    ('v1.09', 4019, 'Single', '05'),
    ('v1.09', 4020, 'Single', '10'),
    ('v1.09', 4021, 'Single', '15'),
    ('v1.09', 4022, 'Double', '10'),
    ('v1.09', 4023, 'Double', '17'),
    ('v1.09', 4024, 'Single', '02'),
    ('v1.09', 4025, 'Single', '06'),
    ('v1.09', 4026, 'Single', '10'),
    ('v1.09', 4027, 'Single', '17'),
    ('v1.09', 4028, 'Double', '13'),
    ('v1.09', 4029, 'Double', '16'),
    ('v1.09', 4030, 'Half-Double', '12'),
    ('v1.09', 4031, 'Routine', '22'),
    ('v1.09', 4032, 'Single', '03'),
    ('v1.09', 4033, 'Single', '06'),
    ('v1.09', 4034, 'Single', '09'),
    ('v1.09', 4035, 'Single', '14'),
    ('v1.09', 4036, 'Double', '05'),
    ('v1.09', 4037, 'Double', '11'),
    ('v1.09', 4038, 'Single', '02'),
    ('v1.09', 4039, 'Single', '08'),
    ('v1.09', 4040, 'Single', '12'),
    ('v1.09', 4041, 'Single', '15'),
    ('v1.09', 4042, 'Double', '11'),
    ('v1.09', 4043, 'Double', '17'),
    ('v1.09', 4044, 'Routine', '17'),
    ('v1.09', 4045, 'Single', '02'),
    ('v1.09', 4046, 'Single', '05'),
    ('v1.09', 4047, 'Single', '13'),
    ('v1.09', 4048, 'Single', '16'),
    ('v1.09', 4049, 'Double', '04'),
    ('v1.09', 4050, 'Double', '20'),
    ('v1.09', 4051, 'Half-Double', '17'),
    ('v1.09', 4052, 'Single', '02'),
    ('v1.09', 4053, 'Single', '05'),
    ('v1.09', 4054, 'Single', '10'),
    ('v1.09', 4055, 'Single', '17'),
    ('v1.09', 4056, 'Double', '10'),
    ('v1.09', 4057, 'Double', '14'),
    ('v1.09', 4058, 'Half-Double', '18'),
    ('v1.09', 4059, 'Double', '18'),
    ('v1.09', 4060, 'Single', '02'),
    ('v1.09', 4061, 'Single', '04'),
    ('v1.09', 4062, 'Single', '08'),
    ('v1.09', 4063, 'Single', '14'),
    ('v1.09', 4064, 'Double', '05'),
    ('v1.09', 4065, 'Double', '14'),
    ('v1.09', 4066, 'Routine', '13'),
    ('v1.09', 4067, 'Single', '02'),
    ('v1.09', 4068, 'Single', '04'),
    ('v1.09', 4069, 'Single', '09'),
    ('v1.09', 4070, 'Single', '14'),
    ('v1.09', 4071, 'Double', '06'),
    ('v1.09', 4072, 'Double', '14'),
    ('v1.09', 4073, 'Half-Double', '10'),
    ('v1.09', 4074, 'Routine', '13'),
    ('v1.09', 4075, 'Single', '02'),
    ('v1.09', 4076, 'Single', '05'),
    ('v1.09', 4077, 'Single', '10'),
    ('v1.09', 4078, 'Single', '18'),
    ('v1.09', 4079, 'Double', '12'),
    ('v1.09', 4080, 'Double', '21'),
    ('v1.09', 4081, 'Half-Double', '22'),
    ('v1.09', 4082, 'Single', '02'),
    ('v1.09', 4083, 'Single', '05'),
    ('v1.09', 4084, 'Single', '11'),
    ('v1.09', 4085, 'Single', '16'),
    ('v1.09', 4086, 'Double', '08'),
    ('v1.09', 4087, 'Double', '18'),
    ('v1.09', 4096, 'Single', '06'),
    ('v1.09', 4097, 'Single', '10'),
    ('v1.09', 4098, 'Single', '13'),
    ('v1.09', 4099, 'Single', '19'),
    ('v1.09', 4100, 'Single', '23'),
    ('v1.09', 4101, 'Double', '10'),
    ('v1.09', 4102, 'Double', '14'),
    ('v1.09', 4103, 'Double', '18'),
    ('v1.09', 4104, 'Double', '25'),
    ('v1.09', 4125, 'Single', '06'),
    ('v1.09', 4127, 'Single', '10'),
    ('v1.09', 4129, 'Single', '20'),
    ('v1.09', 4131, 'Double', '06'),
    ('v1.09', 4155, 'Double', '15'),
    ('v1.09', 4169, 'Single', '14'),
    ('v1.09', 4176, 'Single', '06'),
    ('v1.09', 4197, 'Single', '04'),
    ('v1.09', 4199, 'Single', '07'),
    ('v1.09', 4200, 'Single', '10'),
    ('v1.09', 4201, 'Single', '13'),
    ('v1.09', 4202, 'Double', '03'),
    ('v1.09', 4203, 'Double', '10'),
    ('v1.09', 4204, 'Double', '14'),
    ('v1.09', 4205, 'Double', '18'),
    ('v1.09', 4206, 'Routine', '17'),
    ('v1.09', 4217, 'Routine', '13'),
    ('v1.09', 4224, 'Double', '15'),
    ('v1.09', 4228, 'Single', '18'),
    ('v1.09', 4231, 'Single', '17'),
    ('v1.09', 4232, 'Single', '12'),
    ('v1.09', 4237, 'Double', '14'),
    ('v1.09', 4238, 'Double', '15'),
    ('v1.09', 4239, 'Single', '03'),
    ('v1.09', 4240, 'Single', '13'),
    ('v1.09', 4241, 'Double', '03'),
    ('v1.09', 4243, 'Double', '09'),
    ('v1.09', 4244, 'Single', '07'),
    ('v1.09', 4245, 'Single', '15'),
    ('v1.09', 4246, 'Double', '05'),
    ('v1.09', 4247, 'Single', '09'),
    ('v1.09', 4248, 'Single', '15'),
    ('v1.09', 4249, 'Double', '09'),
    ('v1.09', 4250, 'Double', '16'),
    ('v1.09', 4251, 'Single', '07'),
    ('v1.09', 4252, 'Single', '15'),
    ('v1.09', 4253, 'Double', '05'),
    ('v1.09', 4254, 'Double', '16'),
    ('v1.09', 4255, 'Single', '23'),
    ('v1.09', 4256, 'Double', '24'),
    ('v1.09', 4257, 'Single', '08'),
    ('v1.09', 4258, 'Double', '09'),
    ('v1.09', 4261, 'Single', '16'),
    ('v1.09', 4262, 'Single', '05'),
    ('v1.09', 4263, 'Single', '08'),
    ('v1.09', 4264, 'Single', '16'),
    ('v1.09', 4265, 'Double', '09'),
    ('v1.09', 4266, 'Double', '17'),
    ('v1.09', 4267, 'Single', '13'),
    ('v1.09', 4268, 'Single', '20'),
    ('v1.09', 4269, 'Double', '14'),
    ('v1.09', 4270, 'Double', '22'),
    ('v1.09', 4273, 'Single', '16'),
    ('v1.09', 4274, 'Single', '21'),
    ('v1.09', 4275, 'Double', '24'),
    ('v1.09', 4276, 'Single', '18'),
    ('v1.09', 4277, 'Single', '04'),
    ('v1.09', 4278, 'Single', '09'),
    ('v1.09', 4279, 'Single', '13'),
    ('v1.09', 4280, 'Single', '15'),
    ('v1.09', 4281, 'Double', '13'),
    ('v1.09', 4282, 'Single', '03'),
    ('v1.09', 4283, 'Single', '09'),
    ('v1.09', 4284, 'Single', '14'),
    ('v1.09', 4285, 'Single', '20'),
    ('v1.09', 4286, 'Double', '20'),
    ('v1.09', 4295, 'Single', '13'),
    ('v1.09', 4296, 'Single', '17'),
    ('v1.09', 4297, 'Single', '19'),
    ('v1.09', 4298, 'Double', '20'),
    ('v1.09', 4299, 'Double', '22'),
    ('v1.09', 4300, 'Single', '16'),
    ('v1.09', 4301, 'Double', '06'),
    ('v1.09', 4302, 'Double', '16'),
    ('v1.09', 4303, 'Single', '20'),
    ('v1.09', 4304, 'Double', '21'),
    ('v1.09', 4305, 'Single', '05'),
    ('v1.09', 4306, 'Single', '09'),
    ('v1.09', 4309, 'Double', '17'),
    ('v1.09', 4310, 'Single', '05'),
    ('v1.09', 4311, 'Single', '08'),
    ('v1.09', 4312, 'Single', '10'),
    ('v1.09', 4315, 'Single', '06'),
    ('v1.09', 4316, 'Single', '15'),
    ('v1.09', 4317, 'Double', '04'),
    ('v1.09', 4318, 'Double', '16'),
    ('v1.09', 4319, 'Single', '16'),
    ('v1.09', 4323, 'Single', '14'),
    ('v1.09', 4324, 'Single', '19'),
    ('v1.09', 4326, 'Single', '01'),
    ('v1.09', 4327, 'Single', '15'),
    ('v1.09', 4328, 'Double', '19'),
    ('v1.09', 4329, 'Single', '05'),
    ('v1.09', 4330, 'Single', '14'),
    ('v1.09', 4331, 'Single', '18'),
    ('v1.09', 4332, 'Double', '15'),
    ('v1.09', 4333, 'Double', '19'),
    ('v1.10', 4334, 'Single', '20'),
    ('v1.10', 4462, 'Single', '02'),
    ('v1.10', 4463, 'Single', '06'),
    ('v1.10', 4464, 'Single', '10'),
    ('v1.10', 4465, 'Single', '14'),
    ('v1.10', 4466, 'Single', '18'),
    ('v1.10', 4467, 'Double', '07'),
    ('v1.10', 4468, 'Double', '12'),
    ('v1.10', 4469, 'Double', '19'),
    ('v1.10', 6498, 'Single', '15'),
    ('v1.10', 6499, 'Single', '18');

-- Early nonnumeric Routine ratings missed by the numeric search.
CREATE TEMP TABLE _inf_rating_recoveries(
    patch TEXT, sourceKey INTEGER, modeTitle TEXT, level TEXT, PRIMARY KEY (patch, sourceKey)
);
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.03', 3044, 'Routine', '??'),
    ('v1.03', 3089, 'Routine', '??'),
    ('v1.03', 4135, 'Routine', '??');

-- Preserve ratings from the original Infinity Pre-v1.10 snapshot for
-- v1.09 members without a direct rating result. Numeric values agree
-- with the last explicit early Rating Log entry, not the global icon.
-- The four nonnumeric ratings are explicit in the v1.09 chart logs.
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09', 1268, 'Double',             '26'),
    ('v1.09', 1272, 'Single',             '23'),
    ('v1.09', 1276, 'Single',             '18'),
    ('v1.09', 1286, 'Single',             '20'),
    ('v1.09', 2979, 'Double',             '19'),
    ('v1.09', 2984, 'Single',             '19'),
    ('v1.09', 3006, 'Single',             '21'),
    ('v1.09', 3017, 'Single',             '16'),
    ('v1.09', 3039, 'Single',             '15'),
    ('v1.09', 3054, 'Single',             '22'),
    ('v1.09', 3065, 'Single',             '21'),
    ('v1.09', 3087, 'Double',             '16'),
    ('v1.09', 3108, 'Single',             '19'),
    ('v1.09', 3117, 'Single',             '17'),
    ('v1.09', 3130, 'Double Performance', '??'),
    ('v1.09', 3158, 'Routine',            '??'),
    ('v1.09', 3577, 'Single',             '01'),
    ('v1.09', 3614, 'Single',             '21'),
    ('v1.09', 3685, 'Double',             '17'),
    ('v1.09', 3725, 'Single',             '18'),
    ('v1.09', 3733, 'Routine',            '??'),
    ('v1.09', 3892, 'Single',             '22'),
    ('v1.09', 4153, 'Single',             '20'),
    ('v1.09', 4172, 'Single',             '21'),
    ('v1.09', 4177, 'Single',             '14'),
    ('v1.09', 4178, 'Single',             '21'),
    ('v1.09', 4179, 'Single',             '24'),
    ('v1.09', 4180, 'Double',             '15'),
    ('v1.09', 4181, 'Double',             '23'),
    ('v1.09', 4182, 'Double',             '25'),
    ('v1.09', 4188, 'Single',             '22'),
    ('v1.09', 4195, 'Double',             '24'),
    ('v1.09', 4325, 'Double',             '??');

-- Trident's v1.09 mode is SP in Team Infinity's changelog and gameplay.
-- https://web.archive.org/web/20190622162252id_/https://piudev.info/infinity-update/?v=3
-- https://youtu.be/mIxyguw7mRw?t=6
-- The v1.10 overrides come from the explicit Rating Log and Score Converter
-- entries at https://pumpout.anyhowstep.com/charts/1268 and /charts/1276.
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09', 4198, 'Single Performance', '05'),
    ('v1.10', 1268, 'Double',             '25'),
    ('v1.10', 1276, 'Single',             '20');

-- Individual Rating Logs. A rating on its own does not activate a chart.
-- https://pumpout.anyhowstep.com/charts/3623 (no early rating established)
-- https://pumpout.anyhowstep.com/charts/3075 (S21 in v1.10)
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09', 3044, 'Routine', '18'),
    ('v1.09', 3623, 'Single',  '03'),
    ('v1.09', 4135, 'Routine', '17'),
    ('v1.10', 3075, 'Single',  '21');

-- Confirmed in the v1.09 arcade recording, not inferred from a later patch.
-- https://youtu.be/DUmMP57QriU?t=1377 (Anubis D5; v1.10 stays D6)
-- https://youtu.be/DUmMP57QriU?t=2160 (Fallen Angel S21)
-- https://youtu.be/DUmMP57QriU?t=2692 (Kill Them! Short Cut S20/D21)
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09', 3075, 'Single',  '21'),
    ('v1.09', 3603, 'Double',  '05'),
    ('v1.09', 3636, 'Routine', '14'),
    ('v1.09', 3693, 'Routine', '10'),
    ('v1.09', 3702, 'Routine', '13'),
    ('v1.09', 3724, 'Routine', '16'),
    ('v1.09', 4334, 'Single',  '20'),
    ('v1.09', 4335, 'Double',  '21');

-- The v1.09 menu already shows the [P] slots and the later re-rates.
-- v1.10 shows the same chart values; keep the earlier patches unchanged.
-- https://youtu.be/DUmMP57QriU?t=1410 (Dance Vibrations) and ?t=1430 (Energizer)
-- https://youtu.be/DUmMP57QriU?t=1510 (Love Eternal)
-- https://youtu.be/DUmMP57QriU?t=2340 (True)
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09',  789, 'Single Performance', '01'),
    ('v1.09',  790, 'Double Performance', '06'),
    ('v1.09',  791, 'Single Performance', '02'),
    ('v1.09', 3707, 'Double',             '06'),
    ('v1.09', 4211, 'Single',             '18'),
    ('v1.09', 4214, 'Double',             '19');

-- Match changed levels by the same cut, mode and slot in the menu, unless
-- there is evidence of a replacement. Record the new level, not a new chart.
-- https://youtu.be/DUmMP57QriU?t=1440 (Esperanza), ?t=2250 (Passacaglia)
-- https://youtu.be/GEkpgQFkJPo?t=870 (Creatures ov Deception),
-- ?t=596 (Move It Groove It), ?t=1001 (Party 4U)
INSERT INTO _inf_rating_recoveries VALUES
    ('v1.09', 3649, 'Double',  '15'),
    ('v1.09', 4133, 'Double',  '19'),
    ('v1.10', 3009, 'Single',  '13'),
    ('v1.10', 3010, 'Single',  '10'),
    ('v1.10', 3724, 'Routine', '18'),
    ('v1.10', 4123, 'Double',  '22');

INSERT INTO _inf_rating_recoveries VALUES
    ('v1.10', 3599, 'Single',      '01'),
    ('v1.10', 3600, 'Single',      '03'),
    ('v1.10', 3601, 'Single',      '07'),
    ('v1.10', 3602, 'Single',      '14'),
    ('v1.10', 3603, 'Double',      '06'),
    ('v1.10', 3604, 'Double',      '14'),
    ('v1.10', 3605, 'Half-Double', '11'),
    ('v1.10', 3606, 'Routine',     '13'),
    ('v1.10', 4335, 'Double',      '21');

INSERT INTO _inf_rating_recoveries
SELECT 'v1.10', x.sourceKey, x.modeTitle, x.level
FROM _inf_v110_menu x JOIN chart c ON c.chartId = x.sourceKey AND c.songId = x.songId
WHERE NOT EXISTS (
    SELECT 1 FROM _inf_rating_recoveries r
    WHERE r.patch = 'v1.09' AND r.sourceKey = x.sourceKey
      AND r.modeTitle = x.modeTitle AND r.level = x.level
);

-- Existing v1.10 crossover charts: Pump Out confirms membership, but lacks
-- versioned ratings for these IDs. Match Team Infinity's per-song rosters
-- to the same chart IDs using known v1.10 ratings and local rating candidates.
-- https://web.archive.org/web/20190622162258id_/https://piudev.info/infinity-update/?v=4
INSERT INTO _inf_levels VALUES
    -- Rolling Christmas
    ('v1.10',    6, 'Single', '03'),
    ('v1.10',    7, 'Single', '05'),
    ('v1.10',    8, 'Single', '08'),
    ('v1.10',    9, 'Single', '13'),
    ('v1.10',   11, 'Double', '05'),
    ('v1.10',   12, 'Double', '13'),
    -- Ignition Starts
    ('v1.10',  101, 'Single', '08'),
    ('v1.10',  102, 'Single', '15'),
    ('v1.10',  103, 'Double', '10'),
    -- Bullfighter's Song
    ('v1.10',  685, 'Double', '09'),
    ('v1.10',  686, 'Double', '17'),
    ('v1.10',  687, 'Double', '21'),
    ('v1.10',  688, 'Single', '04'),
    ('v1.10',  689, 'Single', '05'),
    ('v1.10',  690, 'Single', '08'),
    ('v1.10',  691, 'Single', '16'),
    -- Deja Vu (Full Song)
    ('v1.10',  969, 'Single', '07'),
    ('v1.10',  970, 'Single', '16'),
    ('v1.10',  971, 'Double', '16'),
    -- Reality
    ('v1.10', 1005, 'Single', '03'),
    ('v1.10', 1006, 'Single', '06'),
    ('v1.10', 1007, 'Single', '08'),
    ('v1.10', 1008, 'Single', '14'),
    ('v1.10', 1009, 'Single', '17'),
    ('v1.10', 1010, 'Double', '04'),
    ('v1.10', 1011, 'Double', '15'),
    ('v1.10', 1012, 'Single Performance', '04'),
    ('v1.10', 1013, 'Double Performance', '02'),
    -- Butterfly
    ('v1.10', 1024, 'Single', '03'),
    ('v1.10', 1025, 'Single', '06'),
    ('v1.10', 1026, 'Single', '08'),
    ('v1.10', 1027, 'Single', '13'),
    ('v1.10', 1028, 'Single', '16'),
    ('v1.10', 1029, 'Double', '07'),
    ('v1.10', 1030, 'Double', '17'),
    ('v1.10', 1031, 'Single Performance', '02'),
    ('v1.10', 1032, 'Double Performance', '03'),
    -- Pine Nut
    ('v1.10', 1103, 'Single', '13'),
    ('v1.10', 1104, 'Single', '20'),
    ('v1.10', 1105, 'Double', '16'),
    -- ASDF
    ('v1.10', 1106, 'Double', '10'),
    ('v1.10', 1107, 'Double', '17'),
    ('v1.10', 1108, 'Single', '09'),
    ('v1.10', 1109, 'Single', '17'),
    -- Infinity RMX
    ('v1.10', 1513, 'Double', '20'),
    ('v1.10', 1514, 'Single', '20'),
    -- Novasonic Mix ver.3
    ('v1.10', 2408, 'Single', '17'),
    ('v1.10', 2409, 'Single', '06'),
    ('v1.10', 2410, 'Double', '19'),
    -- D Gang
    ('v1.10', 2484, 'Single', '18'),
    ('v1.10', 2485, 'Single', '09'),
    ('v1.10', 2486, 'Single', '06'),
    ('v1.10', 2487, 'Single', '04'),
    ('v1.10', 2488, 'Double', '15'),
    ('v1.10', 2489, 'Double', '07');

CREATE TEMP TABLE _inf_chart_tags(patch TEXT, sourceKey INTEGER, labelTitle TEXT, operationTitle TEXT, PRIMARY KEY (patch, sourceKey, labelTitle));
INSERT INTO _inf_chart_tags VALUES
    ('v1.03', 734, 'FREESTYLE', 'INSERT'),
    ('v1.03', 734, 'PERFORMANCE', 'INSERT'),
    ('v1.03', 735, 'NORMAL', 'INSERT'),
    ('v1.03', 735, 'PERFORMANCE', 'INSERT'),
    ('v1.03', 736, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 737, 'HARD', 'INSERT'),
    ('v1.03', 738, 'CRAZY', 'INSERT'),
    ('v1.03', 783, 'FIESTA EX', 'INSERT'),
    ('v1.03', 784, 'HARD', 'INSERT'),
    ('v1.03', 785, 'CRAZY', 'INSERT'),
    ('v1.03', 786, 'ANOTHER', 'INSERT'),
    ('v1.03', 786, 'CRAZY', 'INSERT'),
    ('v1.03', 787, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 788, 'ANOTHER', 'INSERT'),
    ('v1.03', 788, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 789, 'NORMAL', 'INSERT'),
    ('v1.03', 789, 'PERFORMANCE', 'INSERT'),
    ('v1.03', 790, 'FREESTYLE', 'INSERT'),
    ('v1.03', 790, 'PERFORMANCE', 'INSERT'),
    ('v1.03', 791, 'NORMAL', 'INSERT'),
    ('v1.03', 791, 'PERFORMANCE', 'INSERT'),
    ('v1.03', 792, 'FREESTYLE', 'INSERT'),
    ('v1.03', 793, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 794, 'FIESTA EX', 'INSERT'),
    ('v1.03', 795, 'FIESTA EX', 'INSERT'),
    ('v1.03', 796, 'HARD', 'INSERT'),
    ('v1.03', 797, 'CRAZY', 'INSERT'),
    ('v1.03', 972, 'FIESTA', 'INSERT'),
    ('v1.03', 973, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1237, 'INFINITY', 'INSERT'),
    ('v1.03', 1247, 'INFINITY', 'INSERT'),
    ('v1.03', 1248, 'INFINITY', 'INSERT'),
    ('v1.03', 1249, 'INFINITY', 'INSERT'),
    ('v1.03', 1250, 'INFINITY', 'INSERT'),
    ('v1.03', 1251, 'INFINITY', 'INSERT'),
    ('v1.03', 1256, 'INFINITY', 'INSERT'),
    ('v1.03', 1257, 'INFINITY', 'INSERT'),
    ('v1.03', 1258, 'INFINITY', 'INSERT'),
    ('v1.03', 1259, 'INFINITY', 'INSERT'),
    ('v1.03', 1260, 'INFINITY', 'INSERT'),
    ('v1.03', 1264, 'INFINITY', 'INSERT'),
    ('v1.03', 1265, 'INFINITY', 'INSERT'),
    ('v1.03', 1268, 'INFINITY', 'INSERT'),
    ('v1.03', 1272, 'INFINITY', 'INSERT'),
    ('v1.03', 1272, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 1273, 'INFINITY', 'INSERT'),
    ('v1.03', 1274, 'INFINITY', 'INSERT'),
    ('v1.03', 1276, 'INFINITY', 'INSERT'),
    ('v1.03', 1276, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 1278, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 1278, 'INFINITY', 'INSERT'),
    ('v1.03', 1283, 'INFINITY', 'INSERT'),
    ('v1.03', 1284, 'INFINITY', 'INSERT'),
    ('v1.03', 1285, 'INFINITY', 'INSERT'),
    ('v1.03', 1286, 'INFINITY', 'INSERT'),
    ('v1.03', 1286, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 1288, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 1288, 'INFINITY', 'INSERT'),
    ('v1.03', 1543, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1544, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1545, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1610, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1611, 'FIESTA EX', 'INSERT'),
    ('v1.03', 1612, 'FIESTA EX', 'INSERT'),
    ('v1.03', 2978, 'INFINITY', 'INSERT'),
    ('v1.03', 2978, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 2979, 'INFINITY', 'INSERT'),
    ('v1.03', 2979, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 2980, 'INFINITY', 'INSERT'),
    ('v1.03', 2982, 'INFINITY', 'INSERT'),
    ('v1.03', 2984, 'INFINITY', 'INSERT'),
    ('v1.03', 2984, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 2985, 'INFINITY', 'INSERT'),
    ('v1.03', 2986, 'INFINITY', 'INSERT'),
    ('v1.03', 2987, 'INFINITY', 'INSERT'),
    ('v1.03', 2989, 'INFINITY', 'INSERT'),
    ('v1.03', 2990, 'INFINITY', 'INSERT'),
    ('v1.03', 2991, 'INFINITY', 'INSERT'),
    ('v1.03', 2992, 'INFINITY', 'INSERT'),
    ('v1.03', 2993, 'INFINITY', 'INSERT'),
    ('v1.03', 2994, 'INFINITY', 'INSERT'),
    ('v1.03', 2995, 'INFINITY', 'INSERT'),
    ('v1.03', 2996, 'INFINITY', 'INSERT'),
    ('v1.03', 2997, 'INFINITY', 'INSERT'),
    ('v1.03', 2998, 'INFINITY', 'INSERT'),
    ('v1.03', 3001, 'INFINITY', 'INSERT'),
    ('v1.03', 3002, 'INFINITY', 'INSERT'),
    ('v1.03', 3004, 'INFINITY', 'INSERT'),
    ('v1.03', 3006, 'INFINITY', 'INSERT'),
    ('v1.03', 3006, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3007, 'INFINITY', 'INSERT'),
    ('v1.03', 3008, 'INFINITY', 'INSERT'),
    ('v1.03', 3009, 'INFINITY', 'INSERT'),
    ('v1.03', 3010, 'INFINITY', 'INSERT'),
    ('v1.03', 3011, 'INFINITY', 'INSERT'),
    ('v1.03', 3013, 'INFINITY', 'INSERT'),
    ('v1.03', 3014, 'INFINITY', 'INSERT'),
    ('v1.03', 3015, 'INFINITY', 'INSERT'),
    ('v1.03', 3016, 'INFINITY', 'INSERT'),
    ('v1.03', 3017, 'INFINITY', 'INSERT'),
    ('v1.03', 3017, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3018, 'INFINITY', 'INSERT'),
    ('v1.03', 3019, 'INFINITY', 'INSERT'),
    ('v1.03', 3020, 'INFINITY', 'INSERT'),
    ('v1.03', 3021, 'INFINITY', 'INSERT'),
    ('v1.03', 3021, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 3022, 'INFINITY', 'INSERT'),
    ('v1.03', 3022, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 3023, 'INFINITY', 'INSERT'),
    ('v1.03', 3024, 'INFINITY', 'INSERT'),
    ('v1.03', 3025, 'INFINITY', 'INSERT'),
    ('v1.03', 3027, 'INFINITY', 'INSERT'),
    ('v1.03', 3028, 'INFINITY', 'INSERT'),
    ('v1.03', 3029, 'INFINITY', 'INSERT'),
    ('v1.03', 3030, 'INFINITY', 'INSERT'),
    ('v1.03', 3031, 'INFINITY', 'INSERT'),
    ('v1.03', 3032, 'INFINITY', 'INSERT'),
    ('v1.03', 3033, 'INFINITY', 'INSERT'),
    ('v1.03', 3034, 'INFINITY', 'INSERT'),
    ('v1.03', 3035, 'INFINITY', 'INSERT'),
    ('v1.03', 3037, 'INFINITY', 'INSERT'),
    ('v1.03', 3038, 'INFINITY', 'INSERT'),
    ('v1.03', 3039, 'INFINITY', 'INSERT'),
    ('v1.03', 3039, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3040, 'INFINITY', 'INSERT'),
    ('v1.03', 3041, 'INFINITY', 'INSERT'),
    ('v1.03', 3043, 'INFINITY', 'INSERT'),
    ('v1.03', 3043, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 3044, 'FOUR PLAYERS', 'INSERT'),
    ('v1.03', 3044, 'INFINITY', 'INSERT'),
    ('v1.03', 3045, 'INFINITY', 'INSERT'),
    ('v1.03', 3049, 'INFINITY', 'INSERT'),
    ('v1.03', 3051, 'INFINITY', 'INSERT'),
    ('v1.03', 3052, 'INFINITY', 'INSERT'),
    ('v1.03', 3053, 'INFINITY', 'INSERT'),
    ('v1.03', 3054, 'INFINITY', 'INSERT'),
    ('v1.03', 3054, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3056, 'INFINITY', 'INSERT'),
    ('v1.03', 3057, 'INFINITY', 'INSERT'),
    ('v1.03', 3059, 'INFINITY', 'INSERT'),
    ('v1.03', 3059, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 3060, 'INFINITY', 'INSERT'),
    ('v1.03', 3061, 'INFINITY', 'INSERT'),
    ('v1.03', 3062, 'INFINITY', 'INSERT'),
    ('v1.03', 3063, 'INFINITY', 'INSERT'),
    ('v1.03', 3064, 'INFINITY', 'INSERT'),
    ('v1.03', 3065, 'INFINITY', 'INSERT'),
    ('v1.03', 3065, 'MUSIC TRAIN', 'INSERT'),
    ('v1.03', 3065, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3067, 'INFINITY', 'INSERT'),
    ('v1.03', 3068, 'INFINITY', 'INSERT'),
    ('v1.03', 3069, 'INFINITY', 'INSERT'),
    ('v1.03', 3070, 'INFINITY', 'INSERT'),
    ('v1.03', 3072, 'INFINITY', 'INSERT'),
    ('v1.03', 3073, 'INFINITY', 'INSERT'),
    ('v1.03', 3074, 'INFINITY', 'INSERT'),
    ('v1.03', 3076, 'INFINITY', 'INSERT'),
    ('v1.03', 3077, 'INFINITY', 'INSERT'),
    ('v1.03', 3078, 'INFINITY', 'INSERT'),
    ('v1.03', 3080, 'INFINITY', 'INSERT'),
    ('v1.03', 3081, 'INFINITY', 'INSERT'),
    ('v1.03', 3082, 'INFINITY', 'INSERT'),
    ('v1.03', 3083, 'INFINITY', 'INSERT'),
    ('v1.03', 3084, 'INFINITY', 'INSERT'),
    ('v1.03', 3085, 'INFINITY', 'INSERT'),
    ('v1.03', 3086, 'INFINITY', 'INSERT'),
    ('v1.03', 3087, 'INFINITY', 'INSERT'),
    ('v1.03', 3087, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3089, 'FIVE PLAYERS', 'INSERT'),
    ('v1.03', 3089, 'INFINITY', 'INSERT'),
    ('v1.03', 3090, 'INFINITY', 'INSERT'),
    ('v1.03', 3091, 'INFINITY', 'INSERT'),
    ('v1.03', 3094, 'INFINITY', 'INSERT'),
    ('v1.03', 3097, 'INFINITY', 'INSERT'),
    ('v1.03', 3098, 'INFINITY', 'INSERT'),
    ('v1.03', 3099, 'INFINITY', 'INSERT'),
    ('v1.03', 3104, 'INFINITY', 'INSERT'),
    ('v1.03', 3105, 'INFINITY', 'INSERT'),
    ('v1.03', 3106, 'INFINITY', 'INSERT'),
    ('v1.03', 3107, 'INFINITY', 'INSERT'),
    ('v1.03', 3108, 'INFINITY', 'INSERT'),
    ('v1.03', 3108, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3109, 'INFINITY', 'INSERT'),
    ('v1.03', 3110, 'INFINITY', 'INSERT'),
    ('v1.03', 3112, 'INFINITY', 'INSERT'),
    ('v1.03', 3114, 'INFINITY', 'INSERT'),
    ('v1.03', 3115, 'INFINITY', 'INSERT'),
    ('v1.03', 3116, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3116, 'INFINITY', 'INSERT'),
    ('v1.03', 3117, 'INFINITY', 'INSERT'),
    ('v1.03', 3118, 'INFINITY', 'INSERT'),
    ('v1.03', 3119, 'INFINITY', 'INSERT'),
    ('v1.03', 3120, 'INFINITY', 'INSERT'),
    ('v1.03', 3121, 'INFINITY', 'INSERT'),
    ('v1.03', 3577, 'INFINITY', 'INSERT'),
    ('v1.03', 3577, 'PIU DERBY', 'INSERT'),
    ('v1.03', 3599, 'EASY', 'INSERT'),
    ('v1.03', 3599, 'PRO', 'INSERT'),
    ('v1.03', 3600, 'NORMAL', 'INSERT'),
    ('v1.03', 3600, 'PRO', 'INSERT'),
    ('v1.03', 3601, 'HARD', 'INSERT'),
    ('v1.03', 3601, 'PRO', 'INSERT'),
    ('v1.03', 3602, 'CRAZY', 'INSERT'),
    ('v1.03', 3602, 'PRO', 'INSERT'),
    ('v1.03', 3603, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3603, 'PRO', 'INSERT'),
    ('v1.03', 3604, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3604, 'PRO', 'INSERT'),
    ('v1.03', 3605, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3605, 'PRO', 'INSERT'),
    ('v1.03', 3607, 'EASY', 'INSERT'),
    ('v1.03', 3607, 'PRO', 'INSERT'),
    ('v1.03', 3608, 'NORMAL', 'INSERT'),
    ('v1.03', 3608, 'PRO', 'INSERT'),
    ('v1.03', 3609, 'HARD', 'INSERT'),
    ('v1.03', 3609, 'PRO', 'INSERT'),
    ('v1.03', 3610, 'CRAZY', 'INSERT'),
    ('v1.03', 3610, 'PRO', 'INSERT'),
    ('v1.03', 3611, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3611, 'PRO', 'INSERT'),
    ('v1.03', 3612, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3612, 'PRO', 'INSERT'),
    ('v1.03', 3613, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3613, 'PRO', 'INSERT'),
    ('v1.03', 3614, 'INFINITY', 'INSERT'),
    ('v1.03', 3614, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3615, 'EASY', 'INSERT'),
    ('v1.03', 3615, 'PRO', 'INSERT'),
    ('v1.03', 3616, 'NORMAL', 'INSERT'),
    ('v1.03', 3616, 'PRO', 'INSERT'),
    ('v1.03', 3617, 'HARD', 'INSERT'),
    ('v1.03', 3617, 'PRO', 'INSERT'),
    ('v1.03', 3618, 'CRAZY', 'INSERT'),
    ('v1.03', 3618, 'PRO', 'INSERT'),
    ('v1.03', 3619, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3619, 'PRO', 'INSERT'),
    ('v1.03', 3620, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3620, 'PRO', 'INSERT'),
    ('v1.03', 3621, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3621, 'PRO', 'INSERT'),
    ('v1.03', 3623, 'NORMAL', 'INSERT'),
    ('v1.03', 3623, 'PRO', 'INSERT'),
    ('v1.03', 3624, 'HARD', 'INSERT'),
    ('v1.03', 3624, 'PRO', 'INSERT'),
    ('v1.03', 3625, 'CRAZY', 'INSERT'),
    ('v1.03', 3625, 'PRO', 'INSERT'),
    ('v1.03', 3626, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3626, 'PRO', 'INSERT'),
    ('v1.03', 3627, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3627, 'PRO', 'INSERT'),
    ('v1.03', 3628, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3628, 'PRO', 'INSERT'),
    ('v1.03', 3629, 'EASY', 'INSERT'),
    ('v1.03', 3629, 'PRO', 'INSERT'),
    ('v1.03', 3630, 'NORMAL', 'INSERT'),
    ('v1.03', 3630, 'PRO', 'INSERT'),
    ('v1.03', 3631, 'HARD', 'INSERT'),
    ('v1.03', 3631, 'PRO', 'INSERT'),
    ('v1.03', 3632, 'CRAZY', 'INSERT'),
    ('v1.03', 3632, 'PRO', 'INSERT'),
    ('v1.03', 3633, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3633, 'PRO', 'INSERT'),
    ('v1.03', 3634, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3634, 'PRO', 'INSERT'),
    ('v1.03', 3635, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3635, 'PRO', 'INSERT'),
    ('v1.03', 3637, 'EASY', 'INSERT'),
    ('v1.03', 3637, 'PRO', 'INSERT'),
    ('v1.03', 3638, 'NORMAL', 'INSERT'),
    ('v1.03', 3638, 'PRO', 'INSERT'),
    ('v1.03', 3639, 'HARD', 'INSERT'),
    ('v1.03', 3639, 'PRO', 'INSERT'),
    ('v1.03', 3640, 'CRAZY', 'INSERT'),
    ('v1.03', 3640, 'PRO', 'INSERT'),
    ('v1.03', 3641, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3641, 'PRO', 'INSERT'),
    ('v1.03', 3642, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3642, 'PRO', 'INSERT'),
    ('v1.03', 3643, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3643, 'PRO', 'INSERT'),
    ('v1.03', 3644, 'EASY', 'INSERT'),
    ('v1.03', 3644, 'PRO', 'INSERT'),
    ('v1.03', 3645, 'NORMAL', 'INSERT'),
    ('v1.03', 3645, 'PRO', 'INSERT'),
    ('v1.03', 3646, 'HARD', 'INSERT'),
    ('v1.03', 3646, 'PRO', 'INSERT'),
    ('v1.03', 3647, 'CRAZY', 'INSERT'),
    ('v1.03', 3647, 'PRO', 'INSERT'),
    ('v1.03', 3648, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3648, 'PRO', 'INSERT'),
    ('v1.03', 3649, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3649, 'PRO', 'INSERT'),
    ('v1.03', 3650, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3650, 'PRO', 'INSERT'),
    ('v1.03', 3653, 'EASY', 'INSERT'),
    ('v1.03', 3653, 'PRO', 'INSERT'),
    ('v1.03', 3654, 'NORMAL', 'INSERT'),
    ('v1.03', 3654, 'PRO', 'INSERT'),
    ('v1.03', 3655, 'HARD', 'INSERT'),
    ('v1.03', 3655, 'PRO', 'INSERT'),
    ('v1.03', 3656, 'CRAZY', 'INSERT'),
    ('v1.03', 3656, 'PRO', 'INSERT'),
    ('v1.03', 3657, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3657, 'PRO', 'INSERT'),
    ('v1.03', 3658, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3658, 'PRO', 'INSERT'),
    ('v1.03', 3659, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3659, 'PRO', 'INSERT'),
    ('v1.03', 3660, 'INFINITY', 'INSERT'),
    ('v1.03', 3661, 'EASY', 'INSERT'),
    ('v1.03', 3661, 'PRO', 'INSERT'),
    ('v1.03', 3662, 'NORMAL', 'INSERT'),
    ('v1.03', 3662, 'PRO', 'INSERT'),
    ('v1.03', 3663, 'HARD', 'INSERT'),
    ('v1.03', 3663, 'PRO', 'INSERT'),
    ('v1.03', 3664, 'CRAZY', 'INSERT'),
    ('v1.03', 3664, 'PRO', 'INSERT'),
    ('v1.03', 3665, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3665, 'PRO', 'INSERT'),
    ('v1.03', 3666, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3666, 'PRO', 'INSERT'),
    ('v1.03', 3667, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3667, 'PRO', 'INSERT'),
    ('v1.03', 3668, 'INFINITY', 'INSERT'),
    ('v1.03', 3669, 'EASY', 'INSERT'),
    ('v1.03', 3669, 'PRO', 'INSERT'),
    ('v1.03', 3670, 'NORMAL', 'INSERT'),
    ('v1.03', 3670, 'PRO', 'INSERT'),
    ('v1.03', 3671, 'HARD', 'INSERT'),
    ('v1.03', 3671, 'PRO', 'INSERT'),
    ('v1.03', 3672, 'CRAZY', 'INSERT'),
    ('v1.03', 3672, 'PRO', 'INSERT'),
    ('v1.03', 3673, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3673, 'PRO', 'INSERT'),
    ('v1.03', 3674, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3674, 'PRO', 'INSERT'),
    ('v1.03', 3675, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3675, 'PRO', 'INSERT'),
    ('v1.03', 3676, 'CRAZY', 'INSERT'),
    ('v1.03', 3676, 'PRO 2', 'INSERT'),
    ('v1.03', 3677, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3677, 'PRO 2', 'INSERT'),
    ('v1.03', 3678, 'EASY', 'INSERT'),
    ('v1.03', 3678, 'PRO', 'INSERT'),
    ('v1.03', 3679, 'NORMAL', 'INSERT'),
    ('v1.03', 3679, 'PRO', 'INSERT'),
    ('v1.03', 3680, 'HARD', 'INSERT'),
    ('v1.03', 3680, 'PRO', 'INSERT'),
    ('v1.03', 3681, 'CRAZY', 'INSERT'),
    ('v1.03', 3681, 'PRO', 'INSERT'),
    ('v1.03', 3682, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3682, 'PRO', 'INSERT'),
    ('v1.03', 3683, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3683, 'PRO', 'INSERT'),
    ('v1.03', 3684, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3684, 'PRO', 'INSERT'),
    ('v1.03', 3685, 'ANOTHER', 'INSERT'),
    ('v1.03', 3685, 'INFINITY', 'INSERT'),
    ('v1.03', 3685, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3686, 'EASY', 'INSERT'),
    ('v1.03', 3686, 'PRO', 'INSERT'),
    ('v1.03', 3687, 'NORMAL', 'INSERT'),
    ('v1.03', 3687, 'PRO', 'INSERT'),
    ('v1.03', 3688, 'HARD', 'INSERT'),
    ('v1.03', 3688, 'PRO', 'INSERT'),
    ('v1.03', 3689, 'CRAZY', 'INSERT'),
    ('v1.03', 3689, 'PRO', 'INSERT'),
    ('v1.03', 3690, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3690, 'PRO', 'INSERT'),
    ('v1.03', 3691, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3691, 'PRO', 'INSERT'),
    ('v1.03', 3692, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3692, 'PRO', 'INSERT'),
    ('v1.03', 3695, 'EASY', 'INSERT'),
    ('v1.03', 3695, 'PRO', 'INSERT'),
    ('v1.03', 3696, 'NORMAL', 'INSERT'),
    ('v1.03', 3696, 'PRO', 'INSERT'),
    ('v1.03', 3697, 'HARD', 'INSERT'),
    ('v1.03', 3697, 'PRO', 'INSERT'),
    ('v1.03', 3698, 'CRAZY', 'INSERT'),
    ('v1.03', 3698, 'PRO', 'INSERT'),
    ('v1.03', 3699, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3699, 'PRO', 'INSERT'),
    ('v1.03', 3700, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3700, 'PRO', 'INSERT'),
    ('v1.03', 3701, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3701, 'PRO', 'INSERT'),
    ('v1.03', 3703, 'EASY', 'INSERT'),
    ('v1.03', 3703, 'PRO', 'INSERT'),
    ('v1.03', 3704, 'NORMAL', 'INSERT'),
    ('v1.03', 3704, 'PRO', 'INSERT'),
    ('v1.03', 3705, 'HARD', 'INSERT'),
    ('v1.03', 3705, 'PRO', 'INSERT'),
    ('v1.03', 3706, 'CRAZY', 'INSERT'),
    ('v1.03', 3706, 'PRO', 'INSERT'),
    ('v1.03', 3707, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3707, 'PRO', 'INSERT'),
    ('v1.03', 3708, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3708, 'PRO', 'INSERT'),
    ('v1.03', 3709, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3709, 'PRO', 'INSERT'),
    ('v1.03', 3710, 'EASY', 'INSERT'),
    ('v1.03', 3710, 'PRO', 'INSERT'),
    ('v1.03', 3711, 'NORMAL', 'INSERT'),
    ('v1.03', 3711, 'PRO', 'INSERT'),
    ('v1.03', 3712, 'HARD', 'INSERT'),
    ('v1.03', 3712, 'PRO', 'INSERT'),
    ('v1.03', 3713, 'CRAZY', 'INSERT'),
    ('v1.03', 3713, 'PRO', 'INSERT'),
    ('v1.03', 3714, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3714, 'PRO', 'INSERT'),
    ('v1.03', 3715, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3715, 'PRO', 'INSERT'),
    ('v1.03', 3716, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3716, 'PRO', 'INSERT'),
    ('v1.03', 3717, 'EASY', 'INSERT'),
    ('v1.03', 3717, 'PRO', 'INSERT'),
    ('v1.03', 3718, 'NORMAL', 'INSERT'),
    ('v1.03', 3718, 'PRO', 'INSERT'),
    ('v1.03', 3719, 'HARD', 'INSERT'),
    ('v1.03', 3719, 'PRO', 'INSERT'),
    ('v1.03', 3720, 'CRAZY', 'INSERT'),
    ('v1.03', 3720, 'PRO', 'INSERT'),
    ('v1.03', 3721, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3721, 'PRO', 'INSERT'),
    ('v1.03', 3722, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3722, 'PRO', 'INSERT'),
    ('v1.03', 3723, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3723, 'PRO', 'INSERT'),
    ('v1.03', 3725, 'INFINITY', 'INSERT'),
    ('v1.03', 3725, 'MUSIC TRAIN', 'INSERT'),
    ('v1.03', 3725, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3770, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3770, 'PRO', 'INSERT'),
    ('v1.03', 3772, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3772, 'PRO', 'INSERT'),
    ('v1.03', 3788, 'EASY', 'INSERT'),
    ('v1.03', 3788, 'PRO', 'INSERT'),
    ('v1.03', 3789, 'NORMAL', 'INSERT'),
    ('v1.03', 3789, 'PRO', 'INSERT'),
    ('v1.03', 3790, 'HARD', 'INSERT'),
    ('v1.03', 3790, 'PRO', 'INSERT'),
    ('v1.03', 3791, 'CRAZY', 'INSERT'),
    ('v1.03', 3791, 'PRO', 'INSERT'),
    ('v1.03', 3792, 'FREESTYLE', 'INSERT'),
    ('v1.03', 3792, 'PRO', 'INSERT'),
    ('v1.03', 3793, 'NIGHTMARE', 'INSERT'),
    ('v1.03', 3793, 'PRO', 'INSERT'),
    ('v1.03', 3794, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 3794, 'PRO', 'INSERT'),
    ('v1.03', 3892, 'INFINITY', 'INSERT'),
    ('v1.03', 3892, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 3917, 'PRO 2', 'INSERT'),
    ('v1.03', 3917, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 4089, 'INFINITY', 'INSERT'),
    ('v1.03', 4091, 'INFINITY', 'INSERT'),
    ('v1.03', 4092, 'INFINITY', 'INSERT'),
    ('v1.03', 4093, 'INFINITY', 'INSERT'),
    ('v1.03', 4095, 'INFINITY', 'INSERT'),
    ('v1.03', 4095, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 4105, 'INFINITY', 'INSERT'),
    ('v1.03', 4106, 'INFINITY', 'INSERT'),
    ('v1.03', 4107, 'INFINITY', 'INSERT'),
    ('v1.03', 4108, 'INFINITY', 'INSERT'),
    ('v1.03', 4109, 'INFINITY', 'INSERT'),
    ('v1.03', 4110, 'INFINITY', 'INSERT'),
    ('v1.03', 4111, 'INFINITY', 'INSERT'),
    ('v1.03', 4112, 'INFINITY', 'INSERT'),
    ('v1.03', 4113, 'INFINITY', 'INSERT'),
    ('v1.03', 4114, 'INFINITY', 'INSERT'),
    ('v1.03', 4115, 'INFINITY', 'INSERT'),
    ('v1.03', 4116, 'INFINITY', 'INSERT'),
    ('v1.03', 4117, 'INFINITY', 'INSERT'),
    ('v1.03', 4118, 'INFINITY', 'INSERT'),
    ('v1.03', 4119, 'INFINITY', 'INSERT'),
    ('v1.03', 4120, 'INFINITY', 'INSERT'),
    ('v1.03', 4121, 'INFINITY', 'INSERT'),
    ('v1.03', 4122, 'INFINITY', 'INSERT'),
    ('v1.03', 4123, 'INFINITY', 'INSERT'),
    ('v1.03', 4126, 'INFINITY', 'INSERT'),
    ('v1.03', 4128, 'INFINITY', 'INSERT'),
    ('v1.03', 4130, 'INFINITY', 'INSERT'),
    ('v1.03', 4132, 'INFINITY', 'INSERT'),
    ('v1.03', 4133, 'INFINITY', 'INSERT'),
    ('v1.03', 4134, 'INFINITY', 'INSERT'),
    ('v1.03', 4135, 'INFINITY', 'INSERT'),
    ('v1.03', 4135, 'THREE PLAYERS', 'INSERT'),
    ('v1.03', 4136, 'INFINITY', 'INSERT'),
    ('v1.03', 4137, 'INFINITY', 'INSERT'),
    ('v1.03', 4138, 'INFINITY', 'INSERT'),
    ('v1.03', 4139, 'INFINITY', 'INSERT'),
    ('v1.03', 4140, 'INFINITY', 'INSERT'),
    ('v1.03', 4141, 'INFINITY', 'INSERT'),
    ('v1.03', 4142, 'INFINITY', 'INSERT'),
    ('v1.03', 4143, 'INFINITY', 'INSERT'),
    ('v1.03', 4144, 'INFINITY', 'INSERT'),
    ('v1.03', 4145, 'INFINITY', 'INSERT'),
    ('v1.03', 4146, 'INFINITY', 'INSERT'),
    ('v1.03', 4147, 'INFINITY', 'INSERT'),
    ('v1.03', 4148, 'INFINITY', 'INSERT'),
    ('v1.03', 4149, 'INFINITY', 'INSERT'),
    ('v1.03', 4150, 'INFINITY', 'INSERT'),
    ('v1.03', 4151, 'INFINITY', 'INSERT'),
    ('v1.03', 4152, 'INFINITY', 'INSERT'),
    ('v1.03', 4153, 'INFINITY', 'INSERT'),
    ('v1.03', 4153, 'MUSIC TRAIN', 'INSERT'),
    ('v1.03', 4153, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4154, 'INFINITY', 'INSERT'),
    ('v1.03', 4156, 'INFINITY', 'INSERT'),
    ('v1.03', 4157, 'INFINITY', 'INSERT'),
    ('v1.03', 4158, 'INFINITY', 'INSERT'),
    ('v1.03', 4159, 'INFINITY', 'INSERT'),
    ('v1.03', 4160, 'INFINITY', 'INSERT'),
    ('v1.03', 4161, 'INFINITY', 'INSERT'),
    ('v1.03', 4162, 'INFINITY', 'INSERT'),
    ('v1.03', 4163, 'INFINITY', 'INSERT'),
    ('v1.03', 4164, 'INFINITY', 'INSERT'),
    ('v1.03', 4165, 'INFINITY', 'INSERT'),
    ('v1.03', 4166, 'INFINITY', 'INSERT'),
    ('v1.03', 4167, 'INFINITY', 'INSERT'),
    ('v1.03', 4168, 'INFINITY', 'INSERT'),
    ('v1.03', 4170, 'INFINITY', 'INSERT'),
    ('v1.03', 4172, 'INFINITY', 'INSERT'),
    ('v1.03', 4172, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4173, 'INFINITY', 'INSERT'),
    ('v1.03', 4174, 'INFINITY', 'INSERT'),
    ('v1.03', 4175, 'INFINITY', 'INSERT'),
    ('v1.03', 4176, 'INFINITY', 'INSERT'),
    ('v1.03', 4176, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4178, 'INFINITY', 'INSERT'),
    ('v1.03', 4178, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4179, 'INFINITY', 'INSERT'),
    ('v1.03', 4179, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4182, 'INFINITY', 'INSERT'),
    ('v1.03', 4182, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4183, 'INFINITY', 'INSERT'),
    ('v1.03', 4184, 'INFINITY', 'INSERT'),
    ('v1.03', 4185, 'INFINITY', 'INSERT'),
    ('v1.03', 4186, 'INFINITY', 'INSERT'),
    ('v1.03', 4187, 'INFINITY', 'INSERT'),
    ('v1.03', 4188, 'INFINITY', 'INSERT'),
    ('v1.03', 4188, 'MUSIC TRAIN', 'INSERT'),
    ('v1.03', 4188, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4189, 'INFINITY', 'INSERT'),
    ('v1.03', 4190, 'INFINITY', 'INSERT'),
    ('v1.03', 4191, 'INFINITY', 'INSERT'),
    ('v1.03', 4192, 'INFINITY', 'INSERT'),
    ('v1.03', 4193, 'INFINITY', 'INSERT'),
    ('v1.03', 4194, 'INFINITY', 'INSERT'),
    ('v1.03', 4195, 'INFINITY', 'INSERT'),
    ('v1.03', 4195, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.03', 4207, 'INFINITY', 'INSERT'),
    ('v1.03', 4208, 'INFINITY', 'INSERT'),
    ('v1.03', 4209, 'INFINITY', 'INSERT'),
    ('v1.03', 4210, 'INFINITY', 'INSERT'),
    ('v1.03', 4211, 'INFINITY', 'INSERT'),
    ('v1.03', 4212, 'INFINITY', 'INSERT'),
    ('v1.03', 4213, 'INFINITY', 'INSERT'),
    ('v1.03', 4214, 'INFINITY', 'INSERT'),
    ('v1.03', 4215, 'INFINITY', 'INSERT'),
    ('v1.03', 4218, 'INFINITY', 'INSERT'),
    ('v1.03', 4219, 'INFINITY', 'INSERT'),
    ('v1.03', 4220, 'INFINITY', 'INSERT'),
    ('v1.03', 4221, 'INFINITY', 'INSERT'),
    ('v1.03', 4222, 'INFINITY', 'INSERT'),
    ('v1.03', 4223, 'INFINITY', 'INSERT'),
    ('v1.03', 4225, 'INFINITY', 'INSERT'),
    ('v1.03', 4226, 'HALF-DOUBLE', 'INSERT'),
    ('v1.03', 4226, 'INFINITY', 'INSERT'),
    ('v1.03', 4227, 'INFINITY', 'INSERT'),
    ('v1.03', 4227, 'TWO PLAYERS', 'INSERT'),
    ('v1.03', 4268, 'INFINITY', 'INSERT'),
    ('v1.03', 4268, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.05', 2981, 'INFINITY', 'INSERT'),
    ('v1.05', 3075, 'INFINITY', 'INSERT'),
    ('v1.05', 3143, 'INFINITY', 'INSERT'),
    ('v1.05', 3226, 'INFINITY', 'INSERT'),
    ('v1.05', 3530, 'INFINITY', 'INSERT'),
    ('v1.05', 3535, 'INFINITY', 'INSERT'),
    ('v1.05', 3536, 'INFINITY', 'INSERT'),
    ('v1.05', 3538, 'INFINITY', 'INSERT'),
    ('v1.05', 3574, 'INFINITY', 'INSERT'),
    ('v1.05', 3590, 'HALF-DOUBLE', 'INSERT'),
    ('v1.05', 3590, 'INFINITY', 'INSERT'),
    ('v1.05', 3597, 'HALF-DOUBLE', 'INSERT'),
    ('v1.05', 3597, 'INFINITY', 'INSERT'),
    ('v1.05', 3795, 'INFINITY', 'INSERT'),
    ('v1.05', 3972, 'INFINITY', 'INSERT'),
    ('v1.05', 4170, 'UPDATED', 'INSERT'),
    ('v1.05', 4171, 'INFINITY', 'INSERT'),
    ('v1.05', 4177, 'INFINITY', 'INSERT'),
    ('v1.05', 4177, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.05', 4180, 'INFINITY', 'INSERT'),
    ('v1.05', 4180, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.05', 4181, 'INFINITY', 'INSERT'),
    ('v1.05', 4181, 'UNLOCK REQUIRED', 'INSERT'),
    ('v1.05', 4229, 'INFINITY', 'INSERT'),
    ('v1.05', 4230, 'INFINITY', 'INSERT'),
    ('v1.05', 4242, 'INFINITY', 'INSERT'),
    ('v1.05', 4287, 'INFINITY', 'INSERT'),
    ('v1.05', 4288, 'INFINITY', 'INSERT'),
    ('v1.05', 4289, 'INFINITY', 'INSERT'),
    ('v1.05', 4290, 'INFINITY', 'INSERT'),
    ('v1.05', 4291, 'INFINITY', 'INSERT'),
    ('v1.05', 4292, 'INFINITY', 'INSERT'),
    ('v1.05', 4293, 'INFINITY', 'INSERT'),
    ('v1.05', 4294, 'INFINITY', 'INSERT'),
    ('v1.05', 4297, 'INFINITY', 'INSERT'),
    ('v1.05', 4298, 'INFINITY', 'INSERT'),
    ('v1.05', 4299, 'INFINITY', 'INSERT'),
    ('v1.06', 2973, 'INFINITY', 'INSERT'),
    ('v1.06', 2973, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 2999, 'INFINITY', 'INSERT'),
    ('v1.06', 2999, 'THREE PLAYERS', 'INSERT'),
    ('v1.06', 3000, 'INFINITY', 'INSERT'),
    ('v1.06', 3000, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3079, 'INFINITY', 'INSERT'),
    ('v1.06', 3079, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3088, 'INFINITY', 'INSERT'),
    ('v1.06', 3088, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3193, 'INFINITY', 'INSERT'),
    ('v1.06', 3193, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3564, 'HALF-DOUBLE', 'INSERT'),
    ('v1.06', 3564, 'INFINITY', 'INSERT'),
    ('v1.06', 3567, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3575, 'INFINITY', 'INSERT'),
    ('v1.06', 3575, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 3580, 'HALF-DOUBLE', 'INSERT'),
    ('v1.06', 3580, 'INFINITY', 'INSERT'),
    ('v1.06', 3606, 'INFINITY', 'INSERT'),
    ('v1.06', 3606, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 4124, 'INFINITY', 'INSERT'),
    ('v1.06', 4124, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 4196, 'INFINITY', 'INSERT'),
    ('v1.06', 4196, 'TWO PLAYERS', 'INSERT'),
    ('v1.06', 4216, 'INFINITY', 'INSERT'),
    ('v1.06', 4255, 'INFINITY', 'INSERT'),
    ('v1.06', 4334, 'INFINITY', 'INSERT'),
    ('v1.07', 3126, 'INFINITY', 'INSERT'),
    ('v1.07', 3126, 'THREE PLAYERS', 'INSERT'),
    ('v1.07', 3159, 'INFINITY', 'INSERT'),
    ('v1.07', 3159, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 3537, 'HALF-DOUBLE', 'INSERT'),
    ('v1.07', 3537, 'INFINITY', 'INSERT'),
    ('v1.07', 3576, 'HALF-DOUBLE', 'INSERT'),
    ('v1.07', 3576, 'INFINITY', 'INSERT'),
    ('v1.07', 3588, 'INFINITY', 'INSERT'),
    ('v1.07', 3588, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 3591, 'INFINITY', 'INSERT'),
    ('v1.07', 3591, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 3594, 'INFINITY', 'INSERT'),
    ('v1.07', 3594, 'THREE PLAYERS', 'INSERT'),
    ('v1.07', 3748, 'INFINITY', 'INSERT'),
    ('v1.07', 3748, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 4088, 'INFINITY', 'INSERT'),
    ('v1.07', 4088, 'THREE PLAYERS', 'INSERT'),
    ('v1.07', 4236, 'INFINITY', 'INSERT'),
    ('v1.07', 4236, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 4245, 'INFINITY', 'INSERT'),
    ('v1.07', 4272, 'INFINITY', 'INSERT'),
    ('v1.07', 4278, 'INFINITY', 'INSERT'),
    ('v1.07', 4280, 'INFINITY', 'INSERT'),
    ('v1.07', 4281, 'INFINITY', 'INSERT'),
    ('v1.07', 4272, 'TWO PLAYERS', 'INSERT'),
    ('v1.07', 4335, 'INFINITY', 'INSERT'),
    ('v1.09', 3622, 'PRO 2', 'INSERT'),
    ('v1.09', 3694, 'PRO', 'INSERT'),
    ('v1.09', 3694, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4017, 'HALF-DOUBLE', 'INSERT'),
    ('v1.09', 4017, 'INFINITY', 'INSERT'),
    ('v1.09', 4197, 'INFINITY', 'INSERT'),
    ('v1.09', 4198, 'INFINITY', 'INSERT'),
    ('v1.09', 4199, 'INFINITY', 'INSERT'),
    ('v1.09', 4200, 'INFINITY', 'INSERT'),
    ('v1.09', 4201, 'INFINITY', 'INSERT'),
    ('v1.09', 4202, 'INFINITY', 'INSERT'),
    ('v1.09', 4203, 'INFINITY', 'INSERT'),
    ('v1.09', 4204, 'INFINITY', 'INSERT'),
    ('v1.09', 4205, 'INFINITY', 'INSERT'),
    ('v1.09', 4206, 'INFINITY', 'INSERT'),
    ('v1.09', 4206, 'THREE PLAYERS', 'INSERT'),
    -- Complete the v1.09 Official labels using the Label at Version filter.
    -- https://pumpout.anyhowstep.com/search/results?display=chart&chart_version=1~76&chart_label-at-version=20~76
    ('v1.09', 2974, 'INFINITY', 'INSERT'),
    ('v1.09', 2975, 'INFINITY', 'INSERT'),
    ('v1.09', 2976, 'INFINITY', 'INSERT'),
    ('v1.09', 2977, 'INFINITY', 'INSERT'),
    ('v1.09', 2983, 'INFINITY', 'INSERT'),
    ('v1.09', 2988, 'INFINITY', 'INSERT'),
    ('v1.09', 3003, 'INFINITY', 'INSERT'),
    ('v1.09', 3012, 'INFINITY', 'INSERT'),
    ('v1.09', 3026, 'INFINITY', 'INSERT'),
    ('v1.09', 3036, 'INFINITY', 'INSERT'),
    ('v1.09', 3046, 'INFINITY', 'INSERT'),
    ('v1.09', 3047, 'INFINITY', 'INSERT'),
    ('v1.09', 3048, 'INFINITY', 'INSERT'),
    ('v1.09', 3050, 'INFINITY', 'INSERT'),
    ('v1.09', 3055, 'INFINITY', 'INSERT'),
    ('v1.09', 3058, 'INFINITY', 'INSERT'),
    ('v1.09', 3066, 'INFINITY', 'INSERT'),
    ('v1.09', 3071, 'INFINITY', 'INSERT'),
    ('v1.09', 3111, 'INFINITY', 'INSERT'),
    ('v1.09', 3113, 'INFINITY', 'INSERT'),
    ('v1.07', 3130, 'INFINITY', 'EXISTS'), -- https://youtu.be/jipzZvuWV14?t=1
    ('v1.09', 3130, 'INFINITY', 'EXISTS'),
    ('v1.09', 3146, 'INFINITY', 'INSERT'),
    ('v1.09', 3206, 'INFINITY', 'INSERT'),
    ('v1.09', 3214, 'INFINITY', 'INSERT'),
    ('v1.09', 3221, 'INFINITY', 'INSERT'),
    ('v1.09', 3532, 'INFINITY', 'INSERT'),
    ('v1.09', 3570, 'INFINITY', 'INSERT'),
    ('v1.09', 3571, 'INFINITY', 'INSERT'),
    ('v1.09', 3589, 'INFINITY', 'INSERT'),
    ('v1.09', 3592, 'INFINITY', 'INSERT'),
    ('v1.09', 3651, 'INFINITY', 'INSERT'),
    ('v1.09', 3652, 'INFINITY', 'INSERT'),
    ('v1.09', 3832, 'INFINITY', 'INSERT'),
    ('v1.09', 3866, 'INFINITY', 'INSERT'),
    ('v1.09', 3908, 'INFINITY', 'INSERT'),
    ('v1.09', 3931, 'INFINITY', 'INSERT'),
    ('v1.09', 3969, 'INFINITY', 'INSERT'),
    ('v1.09', 3970, 'INFINITY', 'INSERT'),
    ('v1.09', 3971, 'INFINITY', 'INSERT'),
    ('v1.09', 4059, 'INFINITY', 'INSERT'),
    ('v1.09', 4096, 'INFINITY', 'INSERT'),
    ('v1.09', 4097, 'INFINITY', 'INSERT'),
    ('v1.09', 4098, 'INFINITY', 'INSERT'),
    ('v1.09', 4099, 'INFINITY', 'INSERT'),
    ('v1.09', 4100, 'INFINITY', 'INSERT'),
    ('v1.09', 4101, 'INFINITY', 'INSERT'),
    ('v1.09', 4102, 'INFINITY', 'INSERT'),
    ('v1.09', 4103, 'INFINITY', 'INSERT'),
    ('v1.09', 4104, 'INFINITY', 'INSERT'),
    ('v1.09', 4125, 'INFINITY', 'INSERT'),
    ('v1.09', 4127, 'INFINITY', 'INSERT'),
    ('v1.09', 4129, 'INFINITY', 'INSERT'),
    ('v1.09', 4131, 'INFINITY', 'INSERT'),
    ('v1.09', 4155, 'INFINITY', 'INSERT'),
    ('v1.09', 4169, 'INFINITY', 'INSERT'),
    ('v1.09', 4217, 'INFINITY', 'INSERT'),
    ('v1.09', 4224, 'INFINITY', 'INSERT'),
    ('v1.09', 4228, 'INFINITY', 'INSERT'),
    ('v1.09', 4232, 'INFINITY', 'INSERT'),
    ('v1.05', 4233, 'INFINITY', 'INSERT'),
    ('v1.05', 4234, 'INFINITY', 'INSERT'),
    ('v1.05', 4235, 'INFINITY', 'INSERT'),
    ('v1.09', 4238, 'INFINITY', 'INSERT'),
    ('v1.09', 4244, 'INFINITY', 'INSERT'),
    ('v1.09', 4245, 'INFINITY', 'EXISTS'),
    ('v1.09', 4246, 'INFINITY', 'INSERT'),
    ('v1.09', 4247, 'INFINITY', 'INSERT'),
    ('v1.09', 4248, 'INFINITY', 'INSERT'),
    ('v1.09', 4249, 'INFINITY', 'INSERT'),
    ('v1.09', 4250, 'INFINITY', 'INSERT'),
    ('v1.09', 4251, 'INFINITY', 'INSERT'),
    ('v1.09', 4252, 'INFINITY', 'INSERT'),
    ('v1.09', 4253, 'INFINITY', 'INSERT'),
    ('v1.09', 4254, 'INFINITY', 'INSERT'),
    ('v1.09', 4255, 'INFINITY', 'EXISTS'),
    ('v1.09', 4256, 'INFINITY', 'INSERT'),
    ('v1.09', 4267, 'INFINITY', 'INSERT'),
    ('v1.09', 4269, 'INFINITY', 'INSERT'),
    ('v1.09', 4270, 'INFINITY', 'INSERT'),
    ('v1.09', 4271, 'INFINITY', 'INSERT'),
    ('v1.09', 4275, 'INFINITY', 'INSERT'),
    ('v1.09', 4276, 'INFINITY', 'INSERT'),
    ('v1.09', 4277, 'INFINITY', 'INSERT'),
    ('v1.09', 4278, 'INFINITY', 'EXISTS'),
    ('v1.09', 4279, 'INFINITY', 'INSERT'),
    ('v1.09', 4280, 'INFINITY', 'EXISTS'),
    ('v1.09', 4281, 'INFINITY', 'EXISTS'),
    ('v1.09', 4295, 'INFINITY', 'INSERT'),
    ('v1.09', 4296, 'INFINITY', 'INSERT'),
    ('v1.09', 4297, 'INFINITY', 'EXISTS'),
    ('v1.09', 4298, 'INFINITY', 'EXISTS'),
    ('v1.09', 4299, 'INFINITY', 'EXISTS'),
    ('v1.09', 4305, 'INFINITY', 'INSERT'),
    ('v1.09', 4306, 'INFINITY', 'INSERT'),
    ('v1.05', 4307, 'INFINITY', 'INSERT'),
    ('v1.05', 4308, 'INFINITY', 'INSERT'),
    ('v1.09', 4309, 'INFINITY', 'INSERT'),
    ('v1.09', 4310, 'INFINITY', 'INSERT'),
    ('v1.09', 4311, 'INFINITY', 'INSERT'),
    ('v1.09', 4312, 'INFINITY', 'INSERT'),
    ('v1.05', 4313, 'INFINITY', 'INSERT'),
    ('v1.05', 4314, 'INFINITY', 'INSERT'),
    ('v1.09', 4315, 'INFINITY', 'INSERT'),
    ('v1.09', 4316, 'INFINITY', 'INSERT'),
    ('v1.09', 4317, 'INFINITY', 'INSERT'),
    ('v1.09', 4318, 'INFINITY', 'INSERT'),
    ('v1.09', 4319, 'INFINITY', 'INSERT'),
    ('v1.09', 4320, 'INFINITY', 'INSERT'),
    ('v1.09', 4321, 'INFINITY', 'INSERT'),
    ('v1.09', 4322, 'INFINITY', 'INSERT'),
    ('v1.09', 4323, 'INFINITY', 'INSERT'),
    ('v1.09', 4324, 'INFINITY', 'INSERT'),
    ('v1.09', 4326, 'INFINITY', 'INSERT'),
    ('v1.09', 4327, 'INFINITY', 'INSERT'),
    ('v1.09', 4328, 'INFINITY', 'INSERT'),
    ('v1.09', 4329, 'INFINITY', 'INSERT'),
    ('v1.09', 4330, 'INFINITY', 'INSERT'),
    ('v1.09', 4331, 'INFINITY', 'INSERT'),
    ('v1.09', 4332, 'INFINITY', 'INSERT'),
    ('v1.09', 4333, 'INFINITY', 'INSERT'),
    ('v1.09', 4336, 'INFINITY', 'INSERT'),
    ('v1.09', 4337, 'INFINITY', 'INSERT'),
    ('v1.09', 4338, 'INFINITY', 'INSERT'),
    -- https://pumpout.anyhowstep.com/search/results?display=chart&chart_version=1~76&chart_label-at-version=11~76
    ('v1.09', 203, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 672, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 807, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 963, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 1062, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 1124, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3113, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3150, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3157, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3569, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3581, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3801, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3823, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3840, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3859, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3881, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3903, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3939, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3946, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3978, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3985, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4016, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4031, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4044, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4066, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4074, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 4217, 'TWO PLAYERS', 'INSERT'),
    -- Chart Info in v1.09 identifies the source. The legacy Label Log
    -- separately records the player count for v1.10.
    ('v1.09', 3636, 'PRO 2', 'EXISTS'),
    ('v1.10', 3636, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3693, 'PRO 2', 'EXISTS'),
    ('v1.10', 3693, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3702, 'PRO 2', 'EXISTS'),
    ('v1.10', 3702, 'TWO PLAYERS', 'INSERT'),
    ('v1.09', 3724, 'PRO 2', 'EXISTS'),
    ('v1.10', 3724, 'TWO PLAYERS', 'INSERT'),
    ('v1.10', 6498, 'ANOTHER', 'INSERT'),
    ('v1.10', 6498, 'HARD', 'INSERT'),
    ('v1.10', 6499, 'ANOTHER', 'INSERT'),
    ('v1.10', 6499, 'CRAZY', 'INSERT');

-- Confirmed origins and modes for the independently observed v1.10 slots.
INSERT INTO _inf_chart_tags VALUES
    ('v1.10', 3599, 'EASY', 'INSERT'),
    ('v1.10', 3599, 'PRO', 'INSERT'),
    ('v1.10', 3600, 'NORMAL', 'INSERT'),
    ('v1.10', 3600, 'PRO', 'INSERT'),
    ('v1.10', 3601, 'HARD', 'INSERT'),
    ('v1.10', 3601, 'PRO', 'INSERT'),
    ('v1.10', 3602, 'CRAZY', 'INSERT'),
    ('v1.10', 3602, 'PRO', 'INSERT'),
    ('v1.10', 3603, 'FREESTYLE', 'INSERT'),
    ('v1.10', 3603, 'PRO', 'INSERT'),
    ('v1.10', 3604, 'NIGHTMARE', 'INSERT'),
    ('v1.10', 3604, 'PRO', 'INSERT'),
    ('v1.10', 3605, 'HALF-DOUBLE', 'INSERT'),
    ('v1.10', 3605, 'PRO', 'INSERT'),
    ('v1.10', 3606, 'INFINITY', 'INSERT'),
    ('v1.10', 3606, 'TWO PLAYERS', 'INSERT'),
    ('v1.10', 4334, 'INFINITY', 'EXISTS'),
    ('v1.10', 4335, 'INFINITY', 'EXISTS');

-- Additional v1.09 labels from the version-scoped Official lists.
-- https://pumpout.anyhowstep.com/search/results?display=chart&chart_version=1~76&chart_label-at-version=22~76
-- https://pumpout.anyhowstep.com/search/results?display=chart&chart_version=1~76&chart_label-at-version=21~76
WITH pro2(chartId) AS (
    VALUES
        (3150), (3157), (3521), (3764), (3765), (3796), (3797), (3798), (3799),
        (3800), (3801), (3802), (3803), (3804), (3805), (3806), (3807), (3808),
        (3809), (3810), (3811), (3812), (3813), (3814), (3815), (3816), (3817),
        (3818), (3819), (3820), (3821), (3822), (3823), (3824), (3825), (3826),
        (3827), (3828), (3829), (3830), (3831), (3833), (3834), (3835), (3836),
        (3837), (3838), (3839), (3840), (3841), (3842), (3843), (3844), (3845),
        (3846), (3847), (3848), (3849), (3850), (3851), (3852), (3853), (3854),
        (3855), (3856), (3857), (3858), (3859), (3860), (3861), (3862), (3863),
        (3864), (3865), (3867), (3868), (3869), (3870), (3871), (3872), (3873),
        (3874), (3875), (3876), (3877), (3878), (3879), (3880), (3881), (3882),
        (3883), (3884), (3885), (3886), (3887), (3888), (3889), (3890), (3891),
        (3893), (3894), (3895), (3896), (3897), (3898), (3899), (3900), (3901),
        (3902), (3903), (3904), (3905), (3906), (3907), (3909), (3910), (3911),
        (3912), (3913), (3914), (3915), (3916), (3918), (3919), (3920), (3921),
        (3922), (3923), (3924), (3925), (3926), (3927), (3928), (3929), (3930),
        (3932), (3933), (3934), (3935), (3936), (3937), (3938), (3939), (3940),
        (3941), (3942), (3943), (3944), (3945), (3946), (3947), (3948), (3949),
        (3950), (3951), (3952), (3953), (3954), (3955), (3956), (3957), (3958),
        (3959), (3960), (3961), (3962), (3963), (3964), (3965), (3966), (3967),
        (3968), (3970), (3973), (3974), (3975), (3976), (3977), (3978), (3979),
        (3980), (3981), (3982), (3983), (3984), (3985), (3986), (3987), (3988),
        (3989), (3990), (3991), (3992), (3993), (3994), (3995), (3996), (3997),
        (3998), (3999), (4000), (4001), (4002), (4003), (4004), (4005), (4006),
        (4007), (4008), (4009), (4010), (4011), (4012), (4013), (4014), (4015),
        (4016), (4018), (4019), (4020), (4021), (4022), (4023), (4024), (4025),
        (4026), (4027), (4028), (4029), (4030), (4031), (4032), (4033), (4034),
        (4035), (4036), (4037), (4038), (4039), (4040), (4041), (4042), (4043),
        (4044), (4045), (4046), (4047), (4048), (4049), (4050), (4051), (4052),
        (4053), (4054), (4055), (4056), (4057), (4058), (4060), (4061), (4062),
        (4063), (4064), (4065), (4066), (4067), (4068), (4069), (4070), (4071),
        (4072), (4073), (4074), (4075), (4076), (4077), (4078), (4079), (4080),
        (4081), (4082), (4083), (4084), (4085), (4086), (4087), (4261), (4273),
        (4274), (4282), (4283), (4284), (4285), (4286)
), halfDouble(chartId) AS (
    VALUES
        (3145), (3187), (3188), (3190), (3194), (3197), (3199), (3202), (3204),
        (3207), (3209), (3212), (3215), (3219), (3222), (3224), (3225), (3256),
        (3570), (3732), (3740), (3747), (3755), (3758), (3773), (3785), (3800),
        (3808), (3831), (3839), (3873), (3880), (3886), (3895), (3902), (3908),
        (3922), (3938), (3955), (3968), (3998), (4030), (4051), (4058), (4073),
        (4081)
)
INSERT INTO _inf_chart_tags (patch, sourceKey, labelTitle, operationTitle)
SELECT 'v1.09', chartId, 'PRO 2', 'INSERT' FROM pro2
UNION ALL
SELECT 'v1.09', chartId, 'HALF-DOUBLE', 'INSERT' FROM halfDouble;

-- Remaining assignments verified by all 40 v1.09 Official label filters.
-- This snapshot does not inherit any labels from Pre-v1.10.
WITH verified(labelTitle, chartIds) AS (
    VALUES
    ('ANOTHER', '[
        22, 33, 49, 52, 57, 60, 73, 84, 86, 93, 94, 97,
        112, 156, 157, 167, 171, 194, 205, 210, 238, 243, 276, 277,
        278, 281, 298, 302, 304, 329, 334, 340, 341, 342, 344, 355,
        357, 359, 371, 372, 373, 402, 418, 502, 509, 512, 518, 524,
        561, 604, 619, 621, 623, 626, 627, 631, 632, 633, 641, 644,
        645, 652, 653, 670, 680, 683, 698, 703, 705, 708, 709, 711,
        712, 2361, 2367, 3151, 3153, 3155, 3156, 3160, 3161, 3192, 3252, 3256,
        3257, 3258, 3519, 3525, 3526, 3529, 3539, 3540, 3541, 3542, 3543, 3545,
        3546, 3550, 3551, 3552, 3555, 3556, 3559, 3565, 3573, 3763,
        3824, 4303, 4304
    ]'),
    ('CRAZY', '[
        22, 31, 33, 47, 49, 56, 57, 72, 84, 85, 92, 94,
        107, 111, 112, 121, 125, 135, 139, 147, 151, 161, 166, 167,
        178, 193, 194, 198, 210, 211, 220, 231, 242, 243, 253, 258,
        270, 275, 277, 287, 291, 303, 304, 306, 325, 334, 335, 339,
        341, 351, 355, 356, 366, 368, 372, 380, 393, 401, 402, 404,
        410, 415, 423, 435, 446, 455, 477, 491, 493, 503, 507, 518,
        519, 523, 524, 534, 542, 547, 559, 571, 578, 580, 588, 595,
        598, 608, 622, 623, 627, 628, 640, 642, 651, 653, 669, 680,
        681, 704, 705, 709, 710, 717, 719, 723, 724, 730, 731, 740,
        752, 758, 764, 772, 775, 2322, 2336, 2343, 2361, 2362, 2378, 2385,
        2390, 2401, 2405, 2433, 2447, 2464, 3151, 3154, 3205, 3211, 3218, 3526,
        3529, 3543, 3546, 3552, 3565, 3729, 3737, 3744, 3752, 3762, 3764,
        3769, 3777, 3784, 3797, 3805, 3813, 3820, 3828, 3836, 3844, 3850, 3856,
        3863, 3870, 3877, 3883, 3891, 3899, 3907, 3914, 3921, 3928, 3935, 3943,
        3950, 3953, 3959, 3965, 3975, 3982, 3989, 3995, 4002, 4008, 4013, 4021,
        4027, 4035, 4041, 4048, 4055, 4063, 4070, 4078, 4085, 4240, 4264, 4285,
        4300, 4303
    ]'),
    ('EASY', '[
        3149, 3726, 3734, 3741, 3749, 3759, 3766, 3774, 3781, 3802, 3810, 3817,
        3825, 3833, 3841, 3847, 3853, 3860, 3867, 3874, 3888, 3896, 3904, 3911,
        3918, 3925, 3932, 3940, 3947, 3956, 3962, 3979, 3986, 3992, 3999, 4005,
        4018, 4024, 4032, 4038, 4045, 4052, 4060, 4067, 4075, 4082, 4282
    ]'),
    ('FIESTA', '[
        19, 20, 21, 24, 32, 48, 90, 123, 124, 133, 136, 140,
        145, 148, 150, 190, 199, 200, 207, 226, 228, 229, 235, 244,
        245, 246, 283, 284, 286, 293, 332, 347, 398, 399, 432, 433,
        444, 448, 450, 474, 489, 499, 506, 539, 545, 548, 556, 557,
        599, 605, 617, 618, 637, 664, 666, 668, 701, 760, 799, 800,
        801, 802, 804, 807, 808, 809, 811, 812, 813, 814, 816, 818,
        819, 822, 824, 825, 826, 827, 829, 830, 831, 832, 833, 834,
        835, 838, 840, 841, 844, 845, 846, 847, 848, 849, 850, 857,
        858, 859, 860, 861, 862, 863, 864, 865, 866, 867, 868, 869,
        870, 871, 872, 874, 875, 876, 877, 878, 879, 880, 881, 882,
        883, 886, 887, 891, 892, 893, 895, 897, 898, 901, 903, 905,
        911, 912, 914, 916, 918, 919, 920, 921, 922, 923, 925, 926,
        928, 929, 930, 932, 934, 936, 938, 939, 940, 942, 944, 945,
        946, 948, 949, 951, 952, 953, 954, 956, 957, 958, 959, 960,
        961, 962, 963, 964, 965, 966, 967, 968, 983, 2205, 2206, 2208,
        2209, 2211, 2212, 2213, 2214, 2215, 2250, 2281, 2282, 2284, 2285, 2286,
        2287, 2288, 2289, 2290, 2335, 2337, 2338, 2344, 2383, 2386, 2466, 2503,
        2505
    ]'),
    ('FIESTA 2', '[1553, 1554, 1555, 1556, 1557, 1558]'),
    ('FIESTA EX', '[
        26, 27, 28, 30, 37, 44, 53, 54, 61, 70, 80, 81,
        83, 89, 110, 116, 117, 120, 122, 127, 129, 132, 138, 144,
        153, 160, 163, 164, 169, 174, 176, 192, 195, 197, 201, 202,
        209, 217, 219, 222, 233, 239, 247, 248, 249, 250, 251, 254,
        255, 256, 257, 259, 261, 263, 266, 267, 268, 269, 271, 272,
        273, 288, 289, 290, 295, 299, 300, 321, 323, 331, 336, 337,
        338, 349, 352, 353, 363, 365, 376, 379, 390, 392, 400, 419,
        420, 422, 443, 452, 453, 456, 488, 497, 514, 515, 517, 521,
        540, 543, 564, 567, 568, 576, 584, 585, 586, 606, 616, 639,
        647, 648, 649, 754, 756, 757, 798, 803, 805, 806, 810, 815,
        817, 820, 821, 823, 828, 836, 839, 842, 843, 873, 884, 885,
        888, 889, 890, 894, 896, 902, 904, 906, 907, 908, 909, 910,
        913, 915, 917, 924, 927, 931, 933, 935, 937, 941, 943, 947,
        950, 955, 982, 990, 991, 992, 993, 994, 995, 996, 997, 998,
        999, 1000, 1001, 1002, 1003, 1004, 1014, 1015, 1016, 1017, 1018, 1019,
        1020, 1021, 1022, 1023, 1033, 1034, 1035, 1036, 1037, 1038, 1039, 1040,
        1041, 1042, 1043, 1044, 1045, 1046, 1047, 1048, 1049, 1050, 1051, 1052,
        1053, 1054, 1055, 1056, 1057, 1058, 1059, 1060, 1061, 1062, 1063, 1064,
        1065, 1066, 1067, 1068, 1069, 1070, 1071, 1072, 1073, 1074, 1075, 1076,
        1077, 1078, 1079, 1080, 1081, 1082, 1083, 1084, 1085, 1086, 1087, 1090,
        1091, 1092, 1093, 1094, 1095, 1096, 1097, 1098, 1099, 1100, 1101, 1102,
        1110, 1111, 1112, 1113, 1114, 1115, 1116, 1117, 1118, 1119, 1120, 1121,
        1122, 1123, 1124, 1132, 1133, 1134, 1135, 1136, 1137, 1138, 1139, 1140,
        1141, 1142, 1143, 1144, 1145, 1146, 1147, 1148, 1151, 1152, 1153, 1154,
        1155, 1156, 1157, 1158, 1159, 1160, 1161, 1162, 1163, 1165, 1166, 1167,
        1168, 1169, 1170, 1171, 1172, 1173, 1174, 1175, 1176, 1177, 1179, 1180,
        1181, 1182, 1183, 1184, 1185, 1186, 1187, 1188, 1189, 1190, 1191, 1192,
        1193, 1194, 1195, 1196, 1197, 1198, 1199, 1200, 1201, 1202, 1203, 1204,
        1205, 1206, 1207, 1208, 1209, 1210, 1211, 1212, 1213, 1214, 1559, 1560,
        1561, 1568, 1569, 1570, 1575, 1576, 1577, 1579, 1580, 1581, 1587, 1588,
        1589, 1594, 1595, 1596, 1618, 1619, 1620, 1635, 1636, 1637, 1643, 1644,
        1645, 2098, 2099, 2100, 2101, 2102, 2103, 2104, 2105, 2106, 2107, 2108,
        2109, 2112, 2113, 2114, 2115, 2116, 2117, 2118, 2119, 2120, 2129, 2130,
        2131, 2132, 2133, 2134, 2135, 2136, 2137, 2138, 2139, 2148, 2149, 2150,
        2151, 2152, 2153, 2154, 2155, 2156, 2157, 2207, 2210, 2251, 2283, 2319,
        2320, 2323, 2327, 2384, 2574, 3578, 3579, 3587, 3593, 3595, 4325
    ]'),
    ('FOUR PLAYERS', '[3158, 3733]'),
    ('FREESTYLE', '[
        23, 34, 50, 52, 58, 74, 88, 95, 104, 113, 115, 126,
        130, 142, 152, 154, 156, 168, 172, 188, 204, 205, 223, 224,
        232, 236, 262, 264, 278, 279, 282, 296, 307, 326, 328, 342,
        345, 357, 360, 361, 369, 374, 395, 396, 405, 407, 425, 447,
        478, 486, 494, 496, 510, 525, 535, 537, 561, 563, 565, 590,
        591, 600, 602, 614, 629, 633, 635, 644, 655, 670, 682, 697,
        711, 714, 720, 726, 733, 742, 748, 761, 762, 773, 2326, 2341,
        2366, 2382, 2389, 2404, 2435, 2450, 2468, 2507, 3153, 3198, 3208, 3220,
        3522, 3531, 3534, 3540, 3541, 3548, 3555, 3558, 3566, 3730, 3738, 3745,
        3753, 3756, 3778, 3786, 3798, 3806, 3814, 3821, 3824, 3829, 3837, 3845,
        3851, 3857, 3864, 3871, 3878, 3884, 3893, 3900, 3909, 3915, 3923, 3929,
        3936, 3944, 3951, 3960, 3966, 3976, 3983, 3990, 3996, 4003, 4009, 4014,
        4022, 4028, 4036, 4042, 4049, 4056, 4064, 4071, 4079, 4086, 4241, 4243,
        4258, 4259, 4260, 4265, 4301
    ]'),
    ('GAUNTLET', '[3763, 4261, 4273, 4274]'),
    ('HARD', '[
        18, 29, 46, 55, 71, 73, 82, 91, 93, 106, 109, 119,
        134, 137, 146, 149, 159, 165, 177, 191, 196, 208, 218, 227,
        230, 241, 252, 274, 276, 285, 301, 302, 305, 324, 333, 340,
        350, 354, 364, 367, 371, 378, 391, 403, 409, 414, 421, 434,
        445, 454, 476, 490, 492, 501, 502, 505, 516, 522, 533, 541,
        546, 558, 570, 577, 579, 587, 594, 597, 607, 620, 621, 625,
        626, 638, 641, 650, 652, 667, 679, 702, 703, 707, 708, 716,
        718, 729, 739, 751, 755, 763, 771, 774, 2321, 2342, 2363, 2379,
        2391, 2402, 2406, 2434, 2446, 2465, 2504, 3129, 3155, 3217, 3253, 3539,
        3542, 3545, 3560, 3568, 3573, 3728, 3736, 3743, 3751, 3761, 3768, 3776,
        3783, 3796, 3804, 3812, 3819, 3827, 3835, 3843, 3849, 3855, 3862, 3869,
        3876, 3882, 3890, 3898, 3906, 3913, 3920, 3927, 3934, 3942, 3949, 3958,
        3964, 3974, 3981, 3988, 3994, 4001, 4007, 4012, 4020, 4026, 4034, 4040,
        4047, 4054, 4062, 4069, 4077, 4084, 4231, 4239, 4257, 4263, 4284
    ]'),
    ('MUSIC TRAIN', '[3547, 3582, 3583, 3584, 3585, 3586, 3598]'),
    ('NEW XENESIS', '[3256, 3559]'),
    ('NIGHTMARE', '[
        25, 35, 51, 59, 60, 75, 86, 87, 96, 97, 105, 114,
        131, 141, 143, 155, 157, 170, 171, 173, 189, 206, 216, 234,
        237, 238, 280, 281, 294, 297, 298, 327, 329, 330, 343, 344,
        346, 358, 359, 362, 370, 375, 389, 397, 406, 408, 416, 417,
        418, 436, 449, 451, 479, 487, 495, 498, 508, 509, 511, 512,
        526, 536, 538, 549, 560, 566, 575, 581, 593, 601, 603, 604,
        615, 630, 631, 636, 643, 645, 646, 671, 683, 684, 698, 699,
        712, 713, 715, 721, 722, 725, 727, 732, 741, 749, 759, 2324,
        2339, 2345, 2365, 2367, 2380, 2387, 2403, 2407, 2448, 2467, 3156, 3160,
        3161, 3191, 3192, 3213, 3252, 3257, 3258, 3519, 3525, 3550, 3551, 3556,
        3559, 3572, 3731, 3739, 3746, 3754, 3757, 3765, 3771, 3779, 3787,
        3799, 3807, 3815, 3822, 3830, 3838, 3846, 3852, 3858, 3865, 3872, 3879,
        3885, 3894, 3901, 3910, 3916, 3924, 3930, 3937, 3945, 3952, 3954, 3961,
        3967, 3977, 3984, 3991, 3997, 4004, 4010, 4015, 4023, 4029, 4037, 4043,
        4050, 4057, 4065, 4072, 4080, 4087, 4266, 4286, 4302, 4304
    ]'),
    ('NORMAL', '[
        17, 36, 45, 108, 118, 128, 158, 162, 175, 221, 225, 240,
        260, 265, 322, 348, 377, 394, 424, 437, 475, 500, 513, 520,
        532, 544, 562, 569, 589, 592, 596, 619, 624, 632, 634, 654,
        665, 678, 700, 706, 728, 750, 753, 2325, 2340, 2364, 2381, 2388,
        2449, 2506, 3132, 3148, 3189, 3196, 3200, 3201, 3210, 3216, 3223, 3227,
        3254, 3518, 3523, 3524, 3527, 3533, 3544, 3553, 3554, 3727, 3735, 3742,
        3750, 3760, 3767, 3775, 3782, 3803, 3811, 3818, 3826, 3834, 3842, 3848,
        3854, 3861, 3868, 3875, 3889, 3897, 3905, 3912, 3919, 3926, 3933, 3941,
        3948, 3957, 3963, 3973, 3980, 3987, 3993, 4000, 4006, 4011, 4019, 4025,
        4033, 4039, 4046, 4053, 4061, 4068, 4076, 4083, 4262, 4283
    ]'),
    ('PERFORMANCE', '[373, 425, 590, 672]'),
    ('PRACTICE', '[3127, 3131, 3152, 3255, 3557, 3561]'),
    ('PREMIERE 2', '[
        3190, 3194, 3197, 3199, 3202, 3204, 3207, 3209, 3212, 3215, 3219, 3222,
        3224, 3225
    ]'),
    ('PREMIERE 3', '[3187, 3188]'),
    ('PRO', '[
        3145, 3148, 3149, 3726, 3727, 3728, 3729, 3730, 3731, 3732, 3733, 3734,
        3735, 3736, 3737, 3738, 3739, 3740, 3741, 3742, 3743, 3744, 3745, 3746,
        3747, 3749, 3750, 3751, 3752, 3753, 3754, 3755, 3756, 3757, 3758, 3759,
        3760, 3761, 3762, 3763, 3766, 3767, 3768, 3769, 3771, 3773, 3774, 3775,
        3776, 3777, 3778, 3779, 3780, 3781, 3782, 3783, 3784, 3785, 3786, 3787
    ]'),
    ('QUEST WORLD', '[3596]'),
    ('THREE PLAYERS', '[1045, 3589]'),
    ('WORLD MAX', '[4237]')
)
INSERT INTO _inf_chart_tags (patch, sourceKey, labelTitle, operationTitle)
SELECT CASE WHEN s.sourceKey IS NOT NULL THEN 'v1.03' ELSE 'v1.09' END,
       j.value, v.labelTitle, 'INSERT'
FROM verified v CROSS JOIN json_each(v.chartIds) j
LEFT JOIN _inf_v103_cut_slots s ON s.sourceKey = j.value;
DROP TABLE _inf_v103_cut_slots;

-- Take Out #1014 is the same three-player pattern as in Fiesta EX. The
-- reconstructed v1.03 R13 baseline carries that player count with it.
-- https://pumpout.anyhowstep.com/charts/1014
INSERT INTO _inf_chart_tags VALUES ('v1.03', 1014, 'THREE PLAYERS', 'INSERT');

-- Match the remaining rows in the earlier menus to existing charts by
-- cut, mode, level and slot. The lineup agrees; no replacement is known.
-- Blow Full: https://youtu.be/__qgZvPwdN4?t=2
-- Blowin' It Up: https://youtu.be/PGhZ6mCtjB8?t=4
-- Beat the Ghost and Bullfighter's Song Short Cuts:
-- https://youtu.be/QZ3b1ka9QO0?t=3 and https://youtu.be/9nVS-JhOupM?t=1
-- Don't Bother Me Full: https://youtu.be/qrLXZBnb2eg?t=2
-- Both early Full Song cuts already show two slots in the v1.02 menu;
-- the early We Are S4/S13 roster is also visible in https://youtu.be/kradYDQi5f8?t=1.
CREATE TEMP TABLE _inf_early_slots (sourceKey INTEGER PRIMARY KEY, patch TEXT NOT NULL);
INSERT INTO _inf_early_slots VALUES
    (4232, 'v1.05'), (4295, 'v1.05'), (4296, 'v1.05'),
    (4305, 'v1.05'), (4306, 'v1.05'), (4309, 'v1.05'),
    (4310, 'v1.05'), (4311, 'v1.05'), (4312, 'v1.05'),
    (4244, 'v1.03'), (4246, 'v1.03'), (4277, 'v1.03'), (4279, 'v1.03');

UPDATE _inf_chart_events AS e SET patch = s.patch
FROM _inf_early_slots s WHERE e.sourceKey = s.sourceKey AND e.patch = 'v1.09';
UPDATE _inf_levels AS e SET patch = s.patch
FROM _inf_early_slots s WHERE e.sourceKey = s.sourceKey AND e.patch = 'v1.09';
UPDATE _inf_chart_tags AS e SET patch = s.patch
FROM _inf_early_slots s
WHERE e.sourceKey = s.sourceKey AND e.patch = 'v1.09' AND e.labelTitle = 'INFINITY';
DROP TABLE _inf_early_slots;

-- The v1.02 arcade Full Songs menu is the positive source for the first
-- modeled snapshot. Only move cuts whose Arcade counterpart is already
-- present by v1.03, including the earlier PRO/PRO 2 observations below.
-- https://youtu.be/JhYa-8Pgqmo?t=3 (Baroque Virus through Star Command)
UPDATE _inf_song_events SET patch = 'v1.03'
WHERE patch = 'v1.09' AND songId IN (184, 364, 376, 590, 597, 599, 602, 603, 604);

-- Match these remaining earlier badges to one local candidate per
-- cut/mode/slot. Keep the later numeric ratings dated.
UPDATE _inf_chart_events SET patch = 'v1.03'
WHERE patch = 'v1.09' AND sourceKey IN (1085, 2139, 2215, 4228, 4257, 4258, 4274, 4275, 4276);

-- Use the archived PRO/PRO 2 tags as source evidence without publishing
-- them as labels or inventing an earlier local appearance. These patterns
-- first enter the modeled history in v1.03.
UPDATE _inf_chart_events AS e SET operationTitle = 'INSERT'
WHERE e.patch = 'v1.03' AND e.operationTitle = 'EXISTS'
  AND EXISTS (
      SELECT 1 FROM _inf_chart_tags t
      WHERE (t.patch, t.sourceKey) = (e.patch, e.sourceKey)
        AND t.labelTitle IN ('PRO', 'PRO 2') AND t.operationTitle <> 'DELETE'
  );

CREATE TEMP VIEW _inf_song_catalog AS
SELECT e.* FROM _inf_song_events e
LEFT JOIN _inf_usb_songs u USING (songId)
LEFT JOIN _inf_initial_cuts c USING (songId)
WHERE NOT (
    e.operationTitle IN ('INSERT','CROSS','REVIVE') AND (
        (u.songId IS NOT NULL AND e.patch IN ('v1.06','v1.09'))
        OR (c.songId IS NOT NULL AND e.patch = 'v1.09')
    )
)
UNION ALL
SELECT 'v1.03', songId, 'CROSS', NULL FROM _inf_usb_songs
UNION ALL
SELECT 'v1.03', e.songId, CASE WHEN c.inherited THEN 'CROSS' ELSE e.operationTitle END, NULL
FROM _inf_song_events e JOIN _inf_initial_cuts c USING (songId)
WHERE e.patch = 'v1.09' AND e.operationTitle IN ('INSERT','CROSS','REVIVE');

-- Reuse the documented crossover/return patterns in the later roster, not
-- its new INSERTs. Do not date Routine conversions from the song list.
-- Preserve FAEP 2-2's separately modeled return and the named v1.09
-- additions (e.g. My Way S15, Witch Doctor D11, Pumptris 8-bit H19/D10).
-- Numbers are the nearest known Infinity baselines, not v1.03 footage.
CREATE TEMP TABLE _inf_initial_chart_baseline AS
SELECT e.sourceKey, e.description, 'CROSS' AS operationTitle
FROM _inf_chart_events e JOIN chart c ON c.chartId = e.sourceKey JOIN _inf_usb_songs u USING (songId)
JOIN _inf_levels l USING (patch, sourceKey)
WHERE e.patch = 'v1.09' AND e.operationTitle IN ('CROSS','REVIVE')
  AND l.modeTitle IN ('Single','Double','Half-Double','Single Performance','Double Performance')
  AND l.level <> '??' AND e.sourceKey <> 3557
  -- These archive CROSS rows have no earlier local appearance. The stock
  -- chart history still starts at v1.09, independently of the song.
  AND e.sourceKey NOT IN (3131,3222,3224,3255,3256,3547,3578,3579,3587,3593,3595,3596,3598)
  AND NOT EXISTS (
      SELECT 1 FROM _inf_chart_events p WHERE p.sourceKey = e.sourceKey AND p.patch < e.patch
  )
UNION ALL
-- These cuts are reconstructed independently of their Arcade versions.
-- Electric Full D16 (#4250) is explicitly new in v1.09. The S14 named
-- for Maslo is Arcade, not the separate Full Song S16 (#4261).
SELECT e.sourceKey, e.description,
       CASE WHEN e.operationTitle = 'REVIVE' THEN 'CROSS' ELSE e.operationTitle END
FROM _inf_chart_events e JOIN chart c ON c.chartId = e.sourceKey JOIN _inf_initial_cuts u USING (songId)
JOIN _inf_levels l USING (patch, sourceKey)
WHERE e.patch = 'v1.09' AND e.operationTitle IN ('INSERT','CROSS','REVIVE')
  AND l.modeTitle IN ('Single','Double','Half-Double','Single Performance','Double Performance')
  AND l.level <> '??' AND e.sourceKey <> 4250
  AND NOT EXISTS (
      SELECT 1 FROM _inf_chart_events p WHERE p.sourceKey = e.sourceKey AND p.patch < e.patch
  );

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId, x.description
FROM _inf_song_catalog x JOIN _inf_versions v USING (patch)
JOIN operation o ON o.internalTitle = x.operationTitle
WHERE x.patch = 'v1.10' AND x.operationTitle = 'REVIVE'
ON CONFLICT(songId, versionId) DO UPDATE SET operationId = excluded.operationId;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId, x.description
FROM _inf_song_catalog x JOIN _inf_versions v USING (patch)
JOIN operation o ON o.internalTitle = x.operationTitle
WHERE NOT (x.patch = 'v1.10' AND x.operationTitle = 'REVIVE')
  -- Observed here, but already inherited from the PRO crossovers below.
  AND NOT (x.patch = 'v1.03' AND x.operationTitle = 'CROSS' AND (
      x.songId IN (50,400,424)
      OR x.songId IN (SELECT songId FROM _inf_initial_cuts WHERE inherited)
  ))
  -- Resolve USB-backed boundary events once all PRO ancestors are known.
  AND NOT (x.patch = 'v1.03' AND x.songId IN (SELECT songId FROM _inf_usb_songs));

INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
WITH catalog AS (
    SELECT e.* FROM _inf_chart_events e LEFT JOIN _inf_initial_chart_baseline b USING (sourceKey)
    WHERE e.patch <> 'v1.09' OR b.sourceKey IS NULL
    UNION ALL
    SELECT 'v1.03', sourceKey, operationTitle, NULL FROM _inf_initial_chart_baseline
    UNION ALL
    -- A separately observed v1.09 play/unlock note keeps its own date.
    SELECT 'v1.09', sourceKey, 'EXISTS', description FROM _inf_initial_chart_baseline
    WHERE description IS NOT NULL
)
SELECT c.chartId, v.versionId, o.operationId, x.description
FROM catalog x JOIN chart c ON c.chartId = x.sourceKey
JOIN _inf_versions v USING (patch) JOIN operation o ON o.internalTitle = x.operationTitle;

-- Use the versioned evidence and the explicitly documented snapshot
-- recoveries above. Do not infer ratings from the global chart icon.
CREATE TEMP VIEW _inf_ratings AS
WITH levels AS (
    -- Allocate the newly identified early S18 after the other ratings,
    -- so it does not shift their IDs. The v1.10 S20 already exists.
    SELECT *, CASE WHEN patch = 'v1.06' AND sourceKey = 4334 THEN 2 ELSE 0 END AS allocationOrder
    FROM _inf_levels
    UNION ALL
    SELECT *, CASE
        WHEN patch = 'v1.09' AND sourceKey = 3603 THEN 4
        WHEN (patch = 'v1.09' AND sourceKey IN (3649, 4133))
          OR (patch = 'v1.10' AND sourceKey IN (3009, 3010, 3724, 4123)) THEN 5
        ELSE 1 END
    FROM _inf_rating_recoveries
    UNION ALL
    SELECT 'v1.07', 3130, 'Double', '??', 3
)
SELECT c.chartId, v.versionId, m.modeId, d.difficultyId, x.allocationOrder
FROM levels x JOIN chart c ON c.chartId = x.sourceKey
LEFT JOIN _inf_initial_chart_baseline b USING (sourceKey)
JOIN _inf_versions v ON v.patch = CASE WHEN x.patch = 'v1.09' AND b.sourceKey IS NOT NULL
                                     THEN 'v1.03' ELSE x.patch END
JOIN mode m ON m.internalTitle = x.modeTitle JOIN difficulty d ON d.internalTitle = x.level;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY t.allocationOrder, t.chartId, t.modeId, t.difficultyId),
       t.chartId, t.modeId, t.difficultyId
FROM (
    SELECT chartId, modeId, difficultyId, min(allocationOrder) AS allocationOrder
    FROM _inf_ratings GROUP BY chartId, modeId, difficultyId
) t
WHERE t.allocationOrder < 5 AND NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE (r.chartId, r.modeId, r.difficultyId) = (t.chartId, t.modeId, t.difficultyId)
);

INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, t.chartId, t.versionId
FROM _inf_ratings t JOIN chartRating r USING (chartId, modeId, difficultyId);

CREATE TEMP VIEW _inf_labels AS
WITH tags AS (
    SELECT * FROM _inf_chart_tags
    UNION ALL
    SELECT 'v1.09', sourceKey, 'UNLOCK REQUIRED', 'DELETE'
    FROM _inf_open_v109 WHERE unlockRemoved = 1
    UNION ALL
    -- Player counts in the Team Infinity v1.09/v1.10 changelogs.
    SELECT * FROM (VALUES
        ('v1.09', 3809, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5016, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5024, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5025, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5026, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5029, 'TWO PLAYERS',   'INSERT'),
        ('v1.10', 5030, 'THREE PLAYERS', 'INSERT')
    )
    UNION ALL
    SELECT 'v1.10', x.sourceKey, x.slotLabel, 'EXISTS'
    FROM _inf_v110_menu x JOIN chart c ON c.chartId = x.sourceKey AND c.songId = x.songId
    WHERE x.slotLabel IS NOT NULL
    UNION ALL
    SELECT 'v1.10', x.sourceKey, x.sourceLabel, 'EXISTS'
    FROM _inf_v110_menu x JOIN chart c ON c.chartId = x.sourceKey AND c.songId = x.songId
    WHERE x.sourceLabel IS NOT NULL
    UNION ALL
    SELECT 'v1.10', 3614, 'INFINITY', 'EXISTS'
)
SELECT c.chartId, v.versionId, l.labelId, o.operationId
FROM tags x JOIN chart c ON c.chartId = x.sourceKey
LEFT JOIN _inf_initial_chart_baseline b USING (sourceKey)
JOIN _inf_versions v ON v.patch = CASE WHEN x.patch = 'v1.09' AND b.sourceKey IS NOT NULL
                                      AND x.operationTitle = 'INSERT' AND (
                                          x.labelTitle IN (
                                              'EASY','NORMAL','HARD','CRAZY','FREESTYLE','NIGHTMARE','HALF-DOUBLE','ANOTHER'
                                          )
                                          OR (c.songId IN (SELECT songId FROM _inf_initial_cuts)
                                              AND x.labelTitle IN ('GAUNTLET','MUSIC TRAIN','MISSION ZONE','WORLD MAX','QUEST WORLD'))
                                      ) THEN 'v1.03' ELSE x.patch END
JOIN label l ON l.internalTitle = x.labelTitle JOIN operation o ON o.internalTitle = x.operationTitle;

-- Preserve unrelated label IDs even though the mix-name associations
-- will not be written. Reserve their old allocation offsets in staging.
CREATE TEMP TABLE _inf_label_allocations AS
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY t.chartId, t.labelId) AS chartLabelId, t.chartId, t.labelId
FROM (SELECT DISTINCT chartId, labelId FROM _inf_labels) t
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel cl WHERE (cl.chartId, cl.labelId) = (t.chartId, t.labelId)
);
CREATE TEMP VIEW _chart_label_allocation_base AS
SELECT max(id) AS lastId FROM (
    SELECT max(chartLabelId) AS id FROM chartLabel
    UNION ALL SELECT max(chartLabelId) FROM _inf_label_allocations
);
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT chartLabelId, chartId, labelId FROM _inf_label_allocations
WHERE labelId NOT IN (SELECT labelId FROM _legacy_source_labels);

INSERT INTO _chart_label_input (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, t.operationId, NULL
FROM _inf_labels t JOIN chartLabel cl USING (chartId, labelId)
WHERE t.labelId NOT IN (SELECT labelId FROM _legacy_source_labels);

-- Existing Infinity metadata can supply a display fallback, not an asserted
-- patch-specific correction. Reuse the referenced rows for listed songs
-- and for owners of listed charts, without activating either entity.
-- A descendant inherits the fallback from its earliest known ancestor.
CREATE TEMP VIEW _inf_song_metadata AS
WITH owners(patch, songId) AS (
    SELECT patch, songId FROM _inf_song_catalog WHERE operationTitle <> 'DELETE'
    UNION
    SELECT v.patch, c.songId
    FROM _chart_availability_input e JOIN _inf_versions v USING (versionId) JOIN chart c USING (chartId)
    JOIN operation o USING (operationId) WHERE o.internalTitle <> 'DELETE'
)
SELECT s.songId, v.versionId, p.versionId AS fallbackVersionId
FROM owners s JOIN _inf_versions v USING (patch)
JOIN version p ON p.mixId = v.mixId AND p.internalTitle = 'Pre-v1.10'
WHERE NOT EXISTS (
      SELECT 1 FROM owners e JOIN _inf_versions earlier ON earlier.patch = e.patch
       WHERE e.songId = s.songId
         AND earlier.versionId <> v.versionId
         AND EXISTS (
             SELECT 1 FROM _derived_versionAncestor a
             WHERE a.ancestorId = earlier.versionId
               AND a.versionId = CASE
                   -- Use the new parent chain before v1.10 is reparented.
                   WHEN s.patch = 'v1.10' THEN (SELECT versionId FROM _inf_versions WHERE patch = 'v1.09')
                   ELSE v.versionId
               END
         )
  );

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT x.songTitleId, x.songId, x.languageId, s.versionId
FROM _inf_song_metadata s JOIN songTitleVersion x USING (songId)
WHERE x.versionId = s.fallbackVersionId AND NOT EXISTS (
    SELECT 1 FROM songTitleVersion y
    WHERE y.versionId = s.versionId AND y.songId = s.songId AND y.languageId = x.languageId
);

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT x.songCategoryId, x.songId, s.versionId
FROM _inf_song_metadata s JOIN songCategoryVersion x USING (songId)
WHERE x.versionId = s.fallbackVersionId AND NOT EXISTS (
    SELECT 1 FROM songCategoryVersion y WHERE y.versionId = s.versionId AND y.songId = s.songId
);

-- Restore the nonzero catalog BPM where the aggregate has placeholders.
-- https://pumpout.anyhowstep.com/songs/26
-- https://pumpout.anyhowstep.com/songs/47
-- https://pumpout.anyhowstep.com/songs/112
-- https://pumpout.anyhowstep.com/songs/158
-- Dawn uses the existing tempo ranges for the same two cuts. These
-- describe the audio, not the cabinet's unknown-tempo badge.
-- https://en.namu.wiki/w/Dawn%20Of%20The%20Apocalypse
WITH bpms(songId, bpmMin, bpmMax, patch) AS (
    VALUES
        ( 26, 140, 202, 'v1.03'),
        ( 47, 120, 190, 'v1.03'),
        (112, 120, 190, 'v1.03'),
        (158, 178, 178, 'v1.03'),
        (113, 160, 210, 'v1.03'),
        (167, 100, 210, 'v1.03')
)
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM bpms x JOIN songBpm b USING (songId, bpmMin, bpmMax)
JOIN _inf_versions v USING (patch);

-- Armakitten 2-X's v1.05 loading card shows a tempo range, not fixed 170.
-- https://youtu.be/CHOd66KdXZs?t=6
INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT max(songBpmId) + 1, 607, 130, 170 FROM songBpm;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpm b JOIN _inf_versions v ON v.patch = 'v1.05'
WHERE b.songId = 607 AND b.bpmMin = 130 AND b.bpmMax = 170;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT x.songBpmId, x.songId, s.versionId
FROM _inf_song_metadata s JOIN songBpmVersion x USING (songId)
WHERE x.versionId = s.fallbackVersionId AND NOT EXISTS (
    SELECT 1 FROM songBpmVersion y WHERE y.versionId = s.versionId AND y.songId = s.songId
);

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT x.songCardId, s.versionId, x.operationId, NULL
FROM _inf_song_metadata s JOIN songCard c USING (songId) JOIN songCardVersion x USING (songCardId)
JOIN operation o USING (operationId)
WHERE x.versionId = s.fallbackVersionId AND o.internalTitle <> 'DELETE' AND NOT EXISTS (
    SELECT 1 FROM songCardVersion y
    WHERE y.versionId = s.versionId AND y.songCardId = x.songCardId
);

-- Display fields that were missing in the existing Infinity data. Match
-- the exact song/cut, tempo and cover shown in the v1.10 Official lists.
-- These links do not date tempo or artwork changes, or activate any songs.
-- https://pumpout.anyhowstep.com/search/results?display=song&song_version=1~144
CREATE TEMP TABLE _inf_v110_display(songId INTEGER PRIMARY KEY, bpm REAL, cardFile TEXT);
INSERT INTO _inf_v110_display VALUES
    (  2, 142,    '19.png'),
    ( 15, 146.05, '1.png'),
    (105, 168,    '270.png'),
    (166, 115,    '63.png'),
    (174, 135,    '89.png'),
    (176, 128,    '91.png'),
    (190, 200,    '119.png'),
    (191, 170,    '120.png'),
    (250, 175,    '216.png'),
    (415, 136,    'F40.png'),
    (431, 150,    '807.png'),
    (479, 170,    '416.png'),
    (638, 160,    '15C4.png'),
    (651, 170,    '15B9.png'),
    (696, 140,    '1151A.png');

-- Canonical song credits, also confirmed in the Infinity v1.10 changelog.
-- songArtist is not versioned; these are the same recordings, not alternate
-- Infinity-only performers.
-- https://archefluxx.uk/releases/tokdd05-kill-ep/
-- https://en.namu.wiki/w/Reality(BMS)
INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT s.songId, a.artistId, 1, x.column3
FROM (VALUES (651,'Kesean Beat',''), (174,'Ruriling','feat. ')) x
JOIN song s ON s.songId = x.column1 JOIN artist a ON a.internalTitle = x.column2;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM _inf_v110_display x JOIN songBpm b USING (songId)
JOIN _inf_versions v ON v.patch = 'v1.10'
WHERE b.bpmMin = x.bpm AND b.bpmMax = x.bpm;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM _inf_v110_display x JOIN songCard c USING (songId)
JOIN _inf_versions v ON v.patch = 'v1.10'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE c.path = '/img/card/' || x.cardFile;

-- The trimmed local titles for these exact IDs match the English names
-- in the same catalog. Reuse the existing English title where available.
CREATE TEMP VIEW _inf_v110_english_titles AS
SELECT s.songId, l.languageId, trim(s.internalTitle) AS title
FROM song s JOIN language l ON l.internalTitle = 'English'
WHERE s.songId IN (
    691, 692, 693, 694, 696, 697, 698, 699, 700, 701, 702, 703, 704, 705,
    706, 707, 708, 709, 710, 711, 712, 713, 714, 715, 716, 718, 719, 720,
    721, 722, 723, 724, 725, 726, 727, 728, 729
);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY x.songId),
       x.songId, x.languageId, x.title
FROM _inf_v110_english_titles x
WHERE NOT EXISTS (
    SELECT 1 FROM songTitle t
    WHERE (t.songId, t.languageId, t.title) = (x.songId, x.languageId, x.title)
);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM _inf_v110_english_titles x JOIN songTitle t USING (songId, languageId, title)
JOIN _inf_versions v ON v.patch = 'v1.10';

DROP VIEW _inf_v110_english_titles;
DROP TABLE _inf_v110_display;

-- Retire the synthetic aggregate without re-dating its rows as v1.10
-- events. v1.10 retains its own rows and inherits the v1.09 catalog.
CREATE TEMP TABLE _inf_retired_parent AS
SELECT p.versionId AS oldId, v.versionId AS lateId
FROM _inf_versions x JOIN version v USING (versionId)
JOIN version p ON p.versionId = v.parentVersionId AND p.mixId = v.mixId
WHERE x.patch = 'v1.10' AND p.internalTitle = 'Pre-v1.10';

DELETE FROM songLabelVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songGameIdentifierVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songCardVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songCategoryVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songBpmVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songTitleVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
-- Retire the old aggregate and replace the imported v1.10 chart snapshot
-- with events built against its new ancestry, using the staged inputs.
DELETE FROM chartLabelVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent UNION ALL SELECT lateId FROM _inf_retired_parent);
DELETE FROM chartRatingVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent UNION ALL SELECT lateId FROM _inf_retired_parent);
DELETE FROM chartVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent UNION ALL SELECT lateId FROM _inf_retired_parent);
DELETE FROM _chart_label_input WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM _chart_rating_input WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM _chart_availability_input WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);
DELETE FROM songVersion WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);

-- Expand the retired aggregate into the five archived pre-v1.10 catalogs.
-- Preserve the other array elements, including v1.10 only if already listed.
WITH RECURSIVE paths AS (
    SELECT DISTINCT s.searchId, j.path AS jsonPath, json_extract(s.query, j.path) AS versionIds
    FROM search s CROSS JOIN json_tree(s.query) j
    JOIN _inf_retired_parent r ON j.type = 'integer' AND j.atom = r.oldId
    WHERE j.path GLOB '*.versionIds'
), refs AS (
    SELECT p.searchId, p.jsonPath,
           (SELECT json_group_array(json(value)) FROM (
               SELECT p.versionIds -> CAST(j.key AS INTEGER) AS value, j.key AS position, 0 AS patchOrder
               FROM json_each(p.versionIds) j
               WHERE NOT (j.type = 'integer' AND j.atom = r.oldId)
               UNION ALL
               SELECT json(v.versionId), j.key, v.sortOrder
               FROM json_each(p.versionIds) j JOIN _inf_versions v ON v.patch <> 'v1.10'
               WHERE j.type = 'integer' AND j.atom = r.oldId
               ORDER BY position, patchOrder
           )) AS replacementIds,
           row_number() OVER (PARTITION BY p.searchId ORDER BY p.jsonPath) AS seq
    FROM paths p CROSS JOIN _inf_retired_parent r
), rewritten(searchId, query, seq) AS (
    SELECT s.searchId, s.query, 0 FROM search s
    WHERE EXISTS (SELECT 1 FROM refs r WHERE r.searchId = s.searchId)
    UNION ALL
    SELECT q.searchId, json_replace(q.query, r.jsonPath, json(r.replacementIds)), r.seq
    FROM rewritten q JOIN refs r ON r.searchId = q.searchId AND r.seq = q.seq + 1
)
UPDATE search AS s SET query = q.query
FROM rewritten q
WHERE s.searchId = q.searchId AND q.seq > 0
  AND NOT EXISTS (SELECT 1 FROM refs r WHERE r.searchId = q.searchId AND r.seq = q.seq + 1);

-- Replace the aggregate parent with v1.09; v1.10's own events take precedence.
UPDATE version AS v SET parentVersionId = p.versionId
FROM _inf_retired_parent r JOIN _inf_versions p ON p.patch = 'v1.09'
WHERE v.versionId = r.lateId;

DELETE FROM _derived_versionAncestor
WHERE versionId IN (SELECT oldId FROM _inf_retired_parent)
   OR ancestorId IN (SELECT oldId FROM _inf_retired_parent);

INSERT INTO _derived_versionAncestor (versionId, ancestorId, sortOrder, ancestorSortOrder)
SELECT v.versionId, a.ancestorId, v.sortOrder, a.ancestorSortOrder
FROM _inf_retired_parent r JOIN version v ON v.versionId = r.lateId
JOIN _derived_versionAncestor a ON a.versionId = v.parentVersionId;

DELETE FROM version WHERE versionId IN (SELECT oldId FROM _inf_retired_parent);

-- Archive CROSS includes imports from mixes absent in SQLite. A local
-- CROSS needs an earlier positive event for the same entity in another
-- modeled mix. Use version order unless documented otherwise. If there
-- is no such event, use INSERT without claiming a historical debut.
-- Check all six patches, including the v1.10 events inherited from 20.
-- These Fiesta 2 builds were already in use before Infinity v1.09, even
-- though their sortOrder is higher. Use only the verified local song events.
-- https://youtu.be/ulTUJViP3m8 https://youtu.be/rIOiCv9KUF0
-- https://youtu.be/O5Ke8azm3NM https://youtu.be/pZuJx5uTIbo
-- https://youtu.be/ojspvj8d6uE https://youtu.be/bvE33QfcfqY
WITH earlier_fiesta2_songs(songId, sourcePatch) AS (
    VALUES (208, 'v1.30'), (265, 'v1.30'), (266, 'v1.10'),
           (273, 'v1.20'), (274, 'v1.50'), (278, 'v1.20')
)
UPDATE songVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
WHERE e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS')
  AND e.versionId IN (SELECT versionId FROM _inf_versions)
  AND NOT EXISTS (
      SELECT 1
      FROM songVersion prior JOIN version v USING (versionId) JOIN operation o USING (operationId)
      JOIN mix m ON m.mixId = v.mixId
      JOIN _inf_versions current ON current.versionId = e.versionId
      WHERE prior.songId = e.songId AND v.mixId <> current.mixId
        AND o.internalTitle <> 'DELETE'
        AND (v.sortOrder < current.sortOrder OR (
            current.patch = 'v1.09' AND m.internalTitle = 'Fiesta 2' AND o.internalTitle = 'INSERT'
            AND EXISTS (
                SELECT 1 FROM earlier_fiesta2_songs x
                WHERE x.songId = e.songId AND x.sourcePatch = v.internalTitle
            )
        ))
  );

-- The same documented Fiesta 2 chronology applies to these chart IDs.
-- https://www.pumpproplus.com/article-details.aspx?id=E651CFEA-475A-4438-9F5C-DD26C338A71C
-- http://firega.me/andamiro-publica-actualizacion-final-fiesta-2-v1-60/
-- http://firega.me/team-infinity-publica-actualizacion-v1-06/
WITH earlier_fiesta2_charts(chartId, sourcePatch, infinityPatch) AS (
    VALUES (1553, 'v1.10', 'v1.09'), (1554, 'v1.10', 'v1.09'), (1555, 'v1.10', 'v1.09'),
           (1556, 'v1.10', 'v1.09'), (1557, 'v1.10', 'v1.09'), (1558, 'v1.10', 'v1.09'),
           (2574, 'v1.50', 'v1.09'), (1227, 'v1.40', 'v1.06'), (1230, 'v1.60', 'v1.06')
)
UPDATE _chart_availability_input AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
WHERE e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS')
  AND e.versionId IN (SELECT versionId FROM _inf_versions)
  AND NOT EXISTS (
      SELECT 1
       FROM _chart_availability_input prior JOIN version v USING (versionId) JOIN operation o USING (operationId)
      JOIN mix m ON m.mixId = v.mixId
      JOIN _inf_versions current ON current.versionId = e.versionId
      WHERE prior.chartId = e.chartId AND v.mixId <> current.mixId
        AND o.internalTitle <> 'DELETE'
        AND (v.sortOrder < current.sortOrder OR (
             m.internalTitle = 'Fiesta 2' AND o.internalTitle = 'INSERT'
             AND EXISTS (
                 SELECT 1 FROM earlier_fiesta2_charts x
                 WHERE x.chartId = e.chartId AND x.sourcePatch = v.internalTitle
                   AND x.infinityPatch = current.patch
            )
        ))
  );

-- PRO and PRO 2 are the same lineage as Infinity, not crossover sources.
-- https://pumpout.anyhowstep.com/mixes/37/versions
-- https://pumpout.anyhowstep.com/mixes/38/versions
-- Import the six indexed catalogs and independently documented changes.
-- These are partial catalogs, not complete arcade rosters.
INSERT INTO mix (mixId, gameId, internalTitle, parentMixId, sortOrder)
SELECT (SELECT max(mixId) + 1 FROM mix), gameId, 'PRO', NULL, 176
FROM mix WHERE internalTitle = 'Infinity';

INSERT INTO mix (mixId, gameId, internalTitle, parentMixId, sortOrder)
SELECT (SELECT max(mixId) + 1 FROM mix), gameId, 'PRO 2', mixId, 205
FROM mix WHERE internalTitle = 'PRO';

CREATE TEMP TABLE _pro_versions AS
WITH releases(sourceVersion, mixTitle, patch, sortOrder, parentPatch) AS (
    VALUES (177, 'PRO', 'Initial', 176, NULL), (178, 'PRO', 'R5', 181, 'Initial'),
           (179, 'PRO', 'Encore', 191, 'R5'), (180, 'PRO 2', 'r6', 205, 'Encore'),
           (181, 'PRO 2', 'r12', 206, 'r6'), (NULL, 'PRO 2', 'r13', 207, 'r12'),
           (182, 'PRO 2', 'r14', 208, 'r13')
)
-- r13 is a documented technical patch with no catalog changes. Allocate
-- its ID after the six indexed versions so their local IDs do not move.
-- https://web.archive.org/web/20110901022124id_/http://www.piupro.com/page/support/pro-2-arcade-software-updates/
SELECT r.sourceVersion, r.patch, r.sortOrder, r.parentPatch, m.mixId,
       (SELECT max(versionId) FROM version)
       + row_number() OVER (ORDER BY r.sourceVersion IS NULL, r.sourceVersion) AS versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle;

INSERT INTO version (versionId, mixId, internalTitle, parentVersionId, sortOrder)
SELECT n.versionId, n.mixId, n.patch, p.versionId, n.sortOrder
FROM _pro_versions n LEFT JOIN _pro_versions p ON p.patch = n.parentPatch;

-- Oasis has a real introduction in PRO Initial. Its external IDs collide
-- with unrelated local songs/charts; allocate new IDs only for these objects.
CREATE TEMP TABLE _pro_oasis AS SELECT max(songId) + 1 AS songId FROM song;
INSERT INTO song (songId, cutId, internalTitle)
SELECT s.songId, c.cutId, 'Oasis' FROM _pro_oasis s JOIN cut c ON c.internalTitle = 'Arcade';
INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT s.songId, a.artistId, 0, '' FROM _pro_oasis s JOIN artist a ON a.internalTitle = 'KaW';
INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) + 1 FROM songBpm), songId, 145, 145 FROM _pro_oasis;
INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) + 1 FROM songCategory), s.songId, c.categoryId
FROM _pro_oasis s JOIN category c ON c.internalTitle = 'WORLD MUSIC';
INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) + 1 FROM songCard), songId, '/img/card/PE34.png', 0 FROM _pro_oasis;

-- 7160/7161–7168 have affirmative PRO 2 introductions. Chart detail pages
-- identify Another Truth and Deadbeat Boyfriend respectively; the equal
-- numeric IDs in SQLite belong to Pirate or BATTLE NO.1, not these patterns.
CREATE TEMP TABLE _pro_new_chart_ids AS
WITH archived(sourceKey, songId, maker) AS (
    SELECT j.value, s.songId, 'ANDAMIRO'
    FROM _pro_oasis s CROSS JOIN json_each('[7136,7137,7138,7139,7140,7141]') j
    UNION ALL
    SELECT j.value, 858, CASE WHEN j.value <= 7166 THEN 'ANDAMIRO'
                             WHEN j.value = 7168 THEN 'E. HOLNIKER' END
    FROM json_each('[7161,7162,7163,7164,7165,7166,7167,7168]') j
    UNION ALL SELECT 7160, 24, NULL
)
SELECT a.*, (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY sourceKey) AS chartId
FROM archived a;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _pro_new_chart_ids;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _pro_new_chart_ids c JOIN stepmaker s ON s.internalTitle = c.maker;

CREATE TEMP VIEW _pro_chart_keys AS
SELECT sourceKey, chartId FROM _pro_new_chart_ids
UNION ALL
SELECT chartId, chartId FROM chart
WHERE chartId NOT IN (SELECT sourceKey FROM _pro_new_chart_ids)
  AND chartId NOT IN (SELECT chartId FROM _pro_new_chart_ids);

-- Initial is also the earliest modeled retail snapshot. These additional
-- shared songs are evidenced in retail PRO before R5, not necessarily
-- in the first build. This is song evidence, not a chart roster.
-- https://web.archive.org/web/20071016043837id_/http://media.rhythmatic.net:80/archive/Pump%20Pro/prosonglist-final.htm
-- https://youtu.be/QFBBrUSMTOU (Take Me Back, April 2008)
-- https://web.archive.org/web/20081024202313id_/http://www.piupro.com:80/page/pump-it-up-pro-encore/
-- The July PRO 2 list places the r6 additions before r12; r6 is the first
-- modeled PRO 2 snapshot, not proof of their exact debut.
-- https://web.archive.org/web/20100725092009/http://www.piupro.com/page/arcade/pump-it-up-pro-2/#song_list
CREATE TEMP TABLE _pro_additional_songs(
    songId INTEGER PRIMARY KEY, sourceVersion INTEGER NOT NULL
);
INSERT INTO _pro_additional_songs VALUES
    (7, 177), (10, 177),
    (15, 177), -- Ignition Starts Easy and Normal: https://youtu.be/bgjh6Z9iefI
    (16, 177), (24, 177), (34, 177), (41, 177), (65, 177), (265, 177), (272, 177),
    (273, 177), -- Take Me Back is documented by April 2008, before R5.
    (274, 177), (278, 177), (431, 177), (551, 177), (704, 177),
    (435, 179), -- Miss S' story; Encore charts not matched to Fiesta charts
    (550, 179), -- Shooting Star
    (200, 180), (201, 180), (204, 180), (207, 180), (267, 180), (271, 180),
    (279, 180), (280, 180), (556, 180), (561, 180), (562, 180), (563, 180),
    (564, 180), (567, 180), -- Hell Flame's Hard update is recorded on the chart in r12.
    (571, 182), -- C.T.M. Arcade is documented in PRO 2; exact revision unknown.
    (572, 180), (574, 180), (576, 180), (577, 180);

WITH appearances(sourceVersion, songKeys) AS (
    VALUES
      (177, '[127,128,209,264,275,539,540,541,542,543,544,545,546,548,552,927]'),
      (179, '[268,547,549]'), (180, '[858]')
), resolved AS (
    SELECT a.sourceVersion, CASE WHEN j.value = 927 THEN (SELECT songId FROM _pro_oasis) ELSE j.value END AS songId,
           CASE WHEN j.value = 128 THEN 'Song scrolls at double BPM (and displayed so).' END AS evidence
    FROM appearances a CROSS JOIN json_each(a.songKeys) j
    UNION ALL SELECT sourceVersion, songId, NULL FROM _pro_additional_songs
)
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId, x.evidence
FROM resolved x JOIN _pro_versions v USING (sourceVersion)
JOIN operation o ON o.internalTitle = CASE WHEN EXISTS (
    SELECT 1 FROM songVersion e JOIN version p USING (versionId)
    JOIN operation k USING (operationId)
    WHERE e.songId = x.songId AND p.sortOrder < v.sortOrder
      AND p.mixId NOT IN (SELECT mixId FROM _pro_versions) AND k.internalTitle <> 'DELETE'
) THEN 'CROSS' ELSE 'INSERT' END;

-- The r14 changelog adds videos to these songs, not new charts.
-- https://web.archive.org/web/20110901022124id_/http://www.piupro.com/page/support/pro-2-arcade-software-updates/
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, 'Added a BGA in PRO 2 r14.'
FROM _pro_additional_songs s JOIN _pro_versions v ON v.sourceVersion = 182
JOIN operation o ON o.internalTitle = 'UPDATE'
WHERE s.songId IN (200, 572, 574);

-- Recorded PRO patterns that also have independently identified Infinity
-- IDs. A bounded observation is not a claim about the exact debut build.
-- VVV: https://youtu.be/MuEHyf8QCKk https://youtu.be/mdn5anbyQaA
-- Shooting Star: https://youtu.be/UhtecmLuFRI?t=109 https://youtu.be/wMcjWxShi3Q?t=109
-- https://youtu.be/4WKO0XZZOSI https://youtu.be/6Bm-nySIlpw?t=16 https://youtu.be/PtmPjn7wWro
-- Xuxa R6: https://youtu.be/UNwcCnee2S4
-- PRO 2 logs: Hell Flame Hard and EternuS Normal existed before r12;
-- Switchback Crazy and EternuS Half-Double existed before r14.
-- VVV is documented before R5; Switchback Crazy is also seen in the PRO 2
-- beta. The prior ratings of the rerated slots are not documented here.
CREATE TEMP TABLE _pro_additional_charts(
    chartId INTEGER PRIMARY KEY, sourceVersion INTEGER NOT NULL, infinityMode TEXT
);
INSERT INTO _pro_additional_charts VALUES
    (3769, 177, 'S'), (3771, 177, 'D'),
    (3734, 179, 'S'), (3735, 179, 'S'), (3736, 179, 'S'),
    (3737, 179, 'S'), (3738, 179, 'D'), (3739, 179, 'D'),
    (3740, 179, 'HDB'),
    (3875, 180, 'S'), (3913, 180, 'S'), (3880, 181, 'HDB'), (4041, 180, 'S'),
    -- Xuxa's six retail slots have a one-to-one match with the PRO labels
    -- on the Infinity IDs. Assume continuity until the v1.09 re-rates.
    -- The PRO-tagged Half-Double is placed at Encore, the modeled PRO
    -- snapshot with expanded HDB coverage; the recording shows HDB13.
    (3774, 177, NULL), (3775, 177, NULL), (3776, 177, NULL),
    (3777, 177, NULL), (3778, 177, NULL), (3779, 177, NULL),
    (3773, 179, NULL),
    -- The R6 video proves PRO 2, but not the exact PRO 2 revision.
    (3780, 182, NULL), (4051, 182, 'HDB'), (4058, 182, 'HDB');

-- Encore and r14 are the last modeled snapshots of their mixes; this
-- footage documents the slots but does not date the individual debuts.
-- https://youtu.be/bgjh6Z9iefI (Ignition Starts) https://youtu.be/cwKR-ALMQMU (D Gang)
-- https://youtu.be/Ep800277xP4 (Summer Half-Double; also named in the v1.10 notes)
-- https://youtu.be/PkvYXIYmulQ https://youtu.be/CksDqL3RDQ0 (distinct VVV PRO 2 patterns)
-- https://youtu.be/SXAjRg6cWoQ https://youtu.be/btpV6AAJbkA (Rippin' It Up / Rockhill)
-- The contemporaneous R5 report dates D Gang D10 and Ignition Starts D11;
-- Team Infinity identifies the returned Ignition D16 and HDB6 as PRO slots.
-- http://www.piu-pro.com/2008/07/pump-it-up-pro-patch-r5.html
-- https://youtu.be/xHvns1PQPvU https://youtu.be/NVv2GgLsgz8
CREATE TEMP TABLE _pro_recorded_slots AS
WITH slots(chartId, sourceVersion, mode, level, slot) AS (
    VALUES (5017,177,'S',1,'EASY'), (5018,177,'S',3,'NORMAL'),
           (5015,178,'D',10,'NIGHTMARE'), (5020,178,'D',11,'NIGHTMARE'),
           (5023,178,'HDB',4,'HALF-DOUBLE'), (5175,179,'HDB',13,'HALF-DOUBLE'),
           (3749,179,'S',1,'EASY'), (3752,179,'S',10,'CRAZY'), -- exact Easy/Crazy rating pairs; credit is not used as an ID
           (3764,182,'S',15,'CRAZY'), (3765,182,'D',15,'NIGHTMARE'), -- distinct from PRO #3769/#3771
           (3992,182,'S',1,'EASY'), (4000,182,'S',5,'NORMAL')
)
SELECT x.chartId, x.sourceVersion, v.versionId, m.modeId, d.difficultyId, l.labelId
FROM slots x JOIN _pro_versions v USING (sourceVersion)
JOIN mode m ON m.internalAbbreviation = x.mode JOIN difficulty d ON d.value = x.level
JOIN label l ON l.internalTitle = x.slot;

-- Match the pre-R5 retail slots to the named PRO/Infinity patterns. Initial
-- is a baseline for bounded retail observations, not an asserted debut.
-- The confirmed PRO 1 Half-Doubles are bounded by the R5 mode introduction
-- and Encore; use the latter snapshot without dating the individual debut.
-- https://web.archive.org/web/20071016043837id_/http://media.rhythmatic.net:80/archive/Pump%20Pro/prosonglist-final.htm
-- PRO recordings: https://youtu.be/IqBnsdCDhZA https://youtu.be/rtiIBKBGv9M
-- https://youtu.be/JhiK_P26qdw https://youtu.be/_J0-3rqsRT8 https://youtu.be/slTaMzx4nJg
-- https://youtu.be/QFBBrUSMTOU https://youtu.be/3OFNbplsBWw
-- Other unversioned PRO 1 slots (Encore baseline, not release dates):
-- https://youtu.be/zNhkRhkAtqI https://youtu.be/w4sq8gNBhuE https://youtu.be/z8T7DVhOaAI
-- https://youtu.be/biT8rsyCKzI https://youtu.be/baIX8V9tEKY
-- HDB: https://youtu.be/bIP7rCf9ru0 https://youtu.be/qDvjWBshTmk
-- https://youtu.be/ILQqhhjHuK4 https://youtu.be/ldl5r9_bKlY
-- https://youtu.be/6LUAgvWisfM https://youtu.be/giWCS3wIyuI
CREATE TEMP TABLE _pro_slot_matches(
    chartId INTEGER PRIMARY KEY, sourceVersion INTEGER NOT NULL,
    mode TEXT NOT NULL, level INTEGER NOT NULL, slotLabel TEXT
);
INSERT INTO _pro_slot_matches VALUES
    (3149, 177, 'S', 1, 'EASY'), (3148, 177, 'S', 4, 'NORMAL'), -- Hypnosis
    (3726, 177, 'S', 1, 'EASY'), (3727, 177, 'S', 4, 'NORMAL'), -- RE-RAVE
    (3728, 177, 'S', 7, 'HARD'), (3729, 177, 'S', 11, 'CRAZY'),
    (3730, 177, 'D', 7, 'FREESTYLE'), (3731, 177, 'D', 11, 'NIGHTMARE'),
    (3741, 177, 'S', 1, 'EASY'), (3742, 177, 'S', 4, 'NORMAL'), -- Stop! & Go
    (3743, 177, 'S', 6, 'HARD'), (3744, 177, 'S', 9, 'CRAZY'),
    (3745, 177, 'D', 6, 'FREESTYLE'), (3746, 177, 'D', 11, 'NIGHTMARE'),
    (3754, 177, 'D', 12, 'NIGHTMARE'), -- Take Me Back; April 2008
    (3759, 177, 'S', 1, 'EASY'), (3760, 177, 'S', 3, 'NORMAL'), -- Virtual Emotion
    (3761, 177, 'S', 6, 'HARD'), (3762, 177, 'S', 10, 'CRAZY'),
    (3756, 177, 'D', 9, 'FREESTYLE'), (3757, 177, 'D', 13, 'NIGHTMARE'),
    (3781, 177, 'S', 1, 'EASY'), (3782, 177, 'S', 3, 'NORMAL'), -- Y2Z
    (3783, 177, 'S', 6, 'HARD'), (3784, 177, 'S', 10, 'CRAZY'),
    (3786, 177, 'D', 7, 'FREESTYLE'), (3787, 177, 'D', 12, 'NIGHTMARE'),
    (3750, 179, 'S', 4, 'NORMAL'), (3751, 179, 'S', 7, 'HARD'), -- Take Me Back
    (3753, 179, 'D', 7, 'FREESTYLE'),
    (3766, 179, 'S', 1, 'EASY'), (3767, 179, 'S', 7, 'NORMAL'), (3768, 179, 'S', 10, 'HARD'), -- VVV
    (3145, 179, 'HDB', 8, 'HALF-DOUBLE'), (3732, 179, 'HDB', 11, 'HALF-DOUBLE'),
    (3747, 179, 'HDB', 10, 'HALF-DOUBLE'), (3755, 179, 'HDB', 6, 'HALF-DOUBLE'),
    (3758, 179, 'HDB', 9, 'HALF-DOUBLE'), (3785, 179, 'HDB', 7, 'HALF-DOUBLE');

-- The PRO 2 recordings pair the original rating with a distinct Infinity
-- slot in the same Arcade cut. Assume the identified slots carry forward,
-- not that their PRO 2 meters are also Infinity's. Use r14 as the last
-- modeled PRO 2 snapshot for recordings without a revision on screen.
-- Core rosters: https://youtu.be/8WlTvMGaNrA https://youtu.be/9tsM0E7yka4
-- https://youtu.be/4OH5xFhbV7k https://youtu.be/IVSfzK0XUVw https://youtu.be/lt3PnJa6dE4
-- Paired Routine recordings: https://www.youtube.com/playlist?list=PLhea5XyvfhC2nm6bFHaVW9TuEzKPsSn0w
INSERT INTO _pro_slot_matches VALUES
    (3874, 180, 'S', 1, 'EASY'), (3876, 180, 'S', 8, 'HARD'), -- EternuS
    (3877, 180, 'S', 10, 'CRAZY'), (3878, 180, 'D', 5, 'FREESTYLE'),
    (3879, 180, 'D', 9, 'NIGHTMARE'),
    (3888, 182, 'S', 1, 'EASY'), (3889, 182, 'S', 5, 'NORMAL'), -- GO! (EK Mix)
    (3890, 182, 'S', 8, 'HARD'), (3891, 182, 'S', 13, 'CRAZY'),
    (3893, 182, 'D', 7, 'FREESTYLE'), (3894, 182, 'D', 14, 'NIGHTMARE'),
    (3895, 182, 'HDB', 9, 'HALF-DOUBLE'),
    (3911, 180, 'S', 1, 'EASY'), (3912, 180, 'S', 6, 'NORMAL'), -- Hell Flame
    (3914, 180, 'S', 12, 'CRAZY'), (3915, 180, 'D', 6, 'FREESTYLE'),
    (3916, 180, 'D', 13, 'NIGHTMARE'),
    (4038, 182, 'S', 1, 'EASY'), (4039, 182, 'S', 5, 'NORMAL'), -- Switchback
    (4040, 182, 'S', 8, 'HARD'), (4042, 182, 'D', 7, 'FREESTYLE'),
    (4043, 182, 'D', 12, 'NIGHTMARE'),
    (3150, 182, 'R', 9, 'TWO PLAYERS'), (3157, 182, 'R', 12, 'TWO PLAYERS'),
    (3521, 182, 'R', 11, 'TWO PLAYERS'), (3816, 182, 'R', 4, 'TWO PLAYERS'),
    (3840, 182, 'R', 6, 'TWO PLAYERS'), (3881, 182, 'R', 5, 'TWO PLAYERS'),
    (3887, 182, 'R', 10, 'TWO PLAYERS'), (3903, 182, 'R', 13, 'TWO PLAYERS'),
    (3939, 182, 'R', 10, 'TWO PLAYERS'), (3978, 182, 'R', 5, 'TWO PLAYERS'),
    (3985, 182, 'R', 11, 'TWO PLAYERS'), (4016, 182, 'R', 8, 'TWO PLAYERS'),
    (4031, 182, 'R', 13, 'TWO PLAYERS'), (4044, 182, 'R', 11, 'TWO PLAYERS'),
    (4066, 182, 'R', 9, 'TWO PLAYERS'), (5016, 182, 'R', 9, 'TWO PLAYERS');

-- Ratings for this follow-up are allocated after the previous blocks below.
INSERT INTO _pro_additional_charts
SELECT chartId, sourceVersion, NULL
FROM _pro_slot_matches;

WITH appearances(sourceVersion, chartKeys) AS (
    VALUES
      (177, '[3599,3600,3601,3602,3603,3604,3607,3608,3609,3610,3611,3612,3615,3616,3617,3618,3619,
               3621,3623,3624,3625,3626,3627,3629,3630,3631,3632,3634,3635,3637,3638,3639,3640,3641,
               3642,3644,3645,3646,3647,3648,3649,3653,3654,3655,3656,3657,3658,3661,3662,3663,3664,
               3665,3666,3669,3670,3671,3672,3673,3674,3678,3679,3680,3681,3682,3683,3703,3704,3705,
               3706,3707,3708,3710,3711,3712,3713,3714,3715,3772,3788,3789,3790,3791,3792,3793,
               7136,7137,7138,7139,7140,7141]'),
      (178, '[3620,3633,3684,3709,3716,3770]'),
      (179, '[3605,3613,3628,3643,3650,3659,3667,3675,3686,3687,3688,3689,3690,3691,3692,
               3695,3696,3697,3698,3699,3700,3701,3717,3718,3719,3720,3721,3722,3723,3794]'),
      (180, '[3622,3676,3677,3693,3724,7161,7162,7163,7164,7165,7166,7167]'),
      (181, '[3702]'), (182, '[3636,3917,7160,7168]')
), resolved AS (
    SELECT x.sourceVersion, c.chartId
    FROM appearances x CROSS JOIN json_each(x.chartKeys) j JOIN _pro_chart_keys c ON c.sourceKey = j.value
    UNION ALL SELECT sourceVersion, chartId FROM _pro_additional_charts
    UNION ALL SELECT sourceVersion, chartId FROM _pro_recorded_slots
)
INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT c.chartId, v.versionId, o.operationId
FROM resolved c JOIN _pro_versions v USING (sourceVersion)
JOIN operation o ON o.internalTitle = CASE WHEN EXISTS (
    SELECT 1 FROM _chart_availability_input e JOIN version p USING (versionId)
    JOIN operation k USING (operationId)
    WHERE e.chartId = c.chartId AND p.sortOrder < v.sortOrder
      AND p.mixId NOT IN (SELECT mixId FROM _pro_versions) AND k.internalTitle <> 'DELETE'
) THEN 'CROSS' ELSE 'INSERT' END;

WITH changes(sourceVersion, chartId, operationTitle, description) AS (
    VALUES (178, 3635, 'UPDATE', 'Moved from Freestyle to Half-Double.'),
           (178, 3621, 'UPDATE', 'Moved from Nightmare to Half-Double.'),
           (178, 3772, 'UPDATE', 'Moved from Freestyle to Half-Double.'),
           (180, 3672, 'DELETE', NULL),
           (180, 3674, 'DELETE', NULL),
           (181, 3875, 'UPDATE', 'Normal rerated to S5.'),
           (181, 3913, 'UPDATE', 'Hard rerated to S8.'),
           (182, 3702, 'UPDATE', 'Routine updated; no exact r14 rerate established.'),
           (182, 3880, 'UPDATE', 'Half-Double updated.'),
           (182, 4041, 'UPDATE', 'Crazy updated.')
)
INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, v.versionId, o.operationId, x.description
FROM changes x JOIN _pro_versions v USING (sourceVersion)
JOIN operation o ON o.internalTitle = x.operationTitle;

-- The July developer list dates these seven owners before r12. Use the
-- recorded ordinary PRO 2 rows as r6 baselines, not measured r6 levels.
-- Half-Doubles, Routines and the other three revival rosters keep their
-- separate placement. Man Vs. Mountain Crazy is also shown on 28 July.
-- https://web.archive.org/web/20100725092009/http://www.piupro.com/page/arcade/pump-it-up-pro-2/#song_list
-- https://youtu.be/vICuNXVEDYw https://youtu.be/WsVA4EWgeFM
CREATE TEMP TABLE _pro2_july_rosters (songId INTEGER PRIMARY KEY, ordinaryChartIds TEXT NOT NULL);
INSERT INTO _pro2_july_rosters VALUES
    (553, '[3802,3803,3804,3805,3806,3807]'),
    (560, '[3867,3868,3869,3870,3871,3872]'),
    (566, '[3925,3926,3927,3928,3929,3930]'),
    (568, '[3940,3941,3942,3943,3944,3945]'),
    (569, '[3947,3948,3949,3950,3951,3952]'),
    (570, '[3956,3957,3958,3959,3960,3961]'),
    (573, '[4005,4006,4007,4008,4009,4010]');
CREATE TEMP VIEW _pro2_july_charts AS
SELECT c.chartId FROM _pro2_july_rosters x CROSS JOIN json_each(x.ordinaryChartIds) j
JOIN chart c ON c.songId = x.songId AND c.chartId = j.value;

-- Scores from versioned archive pages, plus identified patterns on the
-- retail lists, changelog and arcade recordings above.
CREATE TEMP VIEW _pro_ratings AS
WITH ratings(sourceVersion, levels) AS (
    VALUES
      (177, '[[3599,"S",1],[3600,"S",3],[3601,"S",6],[3602,"S",10],[3603,"D",5],[3604,"D",12],[3607,"S",1],[3608,"S",5],[3609,"S",8],
              [3610,"S",11],[3611,"D",4],[3612,"D",13],[3615,"S",1],[3616,"S",2],[3617,"S",5],[3618,"S",8],[3619,"D",6],[3621,"D",10],
              [3623,"S",2],[3624,"S",5],[3625,"S",8],[3626,"D",6],[3627,"D",10],[3629,"S",1],[3630,"S",3],[3631,"S",8],[3632,"S",10],[3634,"D",12],
              [3635,"D",7],[3637,"S",1],[3638,"S",4],[3639,"S",8],[3640,"S",11],[3641,"D",9],[3642,"D",14],[3644,"S",1],[3645,"S",3],
              [3646,"S",7],[3647,"S",12],[3648,"D",7],[3649,"D",11],[3653,"S",1],[3654,"S",3],[3655,"S",5],[3656,"S",8],[3657,"D",5],
              [3658,"D",9],[3661,"S",1],[3662,"S",5],[3663,"S",10],[3664,"S",13],[3665,"D",10],[3666,"D",15],[3669,"S",1],[3670,"S",4],
              [3671,"S",6],[3672,"S",9],[3673,"D",5],[3674,"D",10],[3678,"S",1],[3679,"S",3],[3680,"S",7],[3681,"S",10],[3682,"D",6],
              [3683,"D",11],[3703,"S",1],[3704,"S",3],[3705,"S",6],[3706,"S",12],[3707,"D",4],[3708,"D",14],[3710,"S",1],[3711,"S",4],
              [3712,"S",6],[3713,"S",9],[3714,"D",7],[3715,"D",10],[3772,"D",12],[3788,"S",1],[3789,"S",3],[3790,"S",7],[3791,"S",12],
              [3792,"D",8],[3793,"D",14],[7136,"S",1],[7137,"S",3],[7138,"S",5],[7139,"S",9],[7140,"D",7],[7141,"D",10],
              [3769,"S",15],[3771,"D",15],[3774,"S",1],[3775,"S",3],[3776,"S",5],
              [3777,"S",11],[3778,"D",8],[3779,"D",13]]'),
       (178, '[[3620,"D",9],[3621,"HDB",10],[3633,"D",8],[3635,"HDB",7],[3684,"HDB",8],[3709,"HDB",5],[3716,"HDB",10],[3770,"D",8],[3772,"HDB",12]]'),
       (179, '[[3605,"HDB",8],[3613,"HDB",8],[3628,"HDB",5],[3643,"HDB",11],[3650,"HDB",6],[3659,"HDB",5],[3667,"HDB",13],
              [3674,"D",11],[3675,"HDB",2],[3686,"S",1],[3687,"S",3],[3688,"S",5],[3689,"S",9],[3690,"D",2],[3691,"D",9],[3692,"HDB",7],
              [3695,"S",1],[3696,"S",3],[3697,"S",7],[3698,"S",8],[3699,"D",4],[3700,"D",9],[3701,"HDB",8],[3717,"S",1],[3718,"S",3],
               [3719,"S",5],[3720,"S",10],[3721,"D",4],[3722,"D",11],[3723,"HDB",6],[3794,"HDB",7],
              [3734,"S",1],[3735,"S",3],[3736,"S",6],[3737,"S",8],[3738,"D",2],[3739,"D",10],[3740,"HDB",7]]'),
      (180, '[[3676,"S",10],[3677,"D",11],[3693,"R",7],[3724,"R",11],[4041,"S",11],[7161,"S",1],[7162,"S",3],[7163,"S",6],[7164,"S",9],
              [7165,"D",3],[7166,"D",11],[7167,"HDB",7]]'),
      (181, '[[3702,"R",8],[3875,"S",5],[3913,"S",8]]'),
      (182, '[[3636,"R",10],[3917,"R",13],[7160,"R",10],[7168,"R",10],[3780,"R",6],
              [3880,"HDB",10],[4051,"HDB",12],[4058,"HDB",12],
              [3802,"S",1],[3803,"S",4],[3804,"S",7],[3805,"S",9],[3806,"D",6],[3807,"D",10],[3808,"HDB",6],[3809,"R",4],
              [3867,"S",1],[3868,"S",2],[3869,"S",6],[3870,"S",10],[3871,"D",6],[3872,"D",10],[3873,"HDB",3],
              [3918,"S",1],[3919,"S",3],[3920,"S",6],[3921,"S",8],[3922,"HDB",6],[3923,"D",6],[3924,"D",11],
              [3925,"S",1],[3926,"S",1],[3927,"S",4],[3928,"S",10],[3929,"D",4],[3930,"D",10],
              [3940,"S",1],[3941,"S",2],[3942,"S",5],[3943,"S",9],[3944,"D",6],[3945,"D",9],[3946,"R",5],
              [3947,"S",1],[3948,"S",3],[3949,"S",6],[3950,"S",10],[3951,"D",2],[3952,"D",11],
              [3956,"S",1],[3957,"S",2],[3958,"S",3],[3959,"S",8],[3960,"D",5],[3961,"D",12],
              [4005,"S",1],[4006,"S",4],[4007,"S",5],[4008,"S",9],[4009,"D",7],[4010,"D",10],
              [4032,"S",1],[4033,"S",4],[4034,"S",7],[4035,"S",10],[4036,"D",3],[4037,"D",8],
              [4067,"S",1],[4068,"S",2],[4069,"S",6],[4070,"S",10],[4071,"D",4],[4072,"D",10]]')
)
SELECT c.chartId, v.versionId, m.modeId, d.difficultyId
FROM ratings x
CROSS JOIN json_each(x.levels) j JOIN _pro_chart_keys c ON c.sourceKey = j.value ->> 0
LEFT JOIN _pro2_july_charts s USING (chartId)
JOIN _pro_versions v ON v.sourceVersion = CASE WHEN s.chartId IS NOT NULL THEN 180 ELSE x.sourceVersion END
JOIN mode m ON m.internalAbbreviation = j.value ->> 1
JOIN difficulty d ON d.value = j.value ->> 2;

-- Reserve the discarded placeholder offsets without inserting rating
-- rows for them, so existing numerical rating IDs remain stable.
WITH reserved(chartId, mode, allocationOrder) AS (
    SELECT chartId, infinityMode, 0 FROM _pro_additional_charts WHERE infinityMode IS NOT NULL
    UNION ALL SELECT 3623, 'S', 0
    UNION ALL SELECT 3780, 'R', 0
    UNION ALL SELECT 3773, 'HDB', 1
), candidates(chartId, modeId, difficultyId, allocationOrder, reserveOnly) AS (
    SELECT chartId, modeId, difficultyId, CASE WHEN chartId BETWEEN 3773 AND 3779 THEN 1 ELSE 0 END, 0
    FROM _pro_ratings
    UNION
    SELECT chartId, modeId, difficultyId, 1, 0
    FROM _inf_ratings WHERE allocationOrder = 5
    UNION
    SELECT x.chartId, m.modeId, d.difficultyId, x.allocationOrder, 1
    FROM reserved x JOIN mode m ON m.internalAbbreviation = x.mode
    JOIN difficulty d ON d.internalTitle = '??'
), numbered AS (
    SELECT (SELECT max(chartRatingId) FROM chartRating)
           + row_number() OVER (ORDER BY x.allocationOrder, x.chartId, x.modeId, x.difficultyId) AS chartRatingId,
           x.chartId, x.modeId, x.difficultyId, x.reserveOnly
    FROM candidates x
    WHERE NOT EXISTS (
        SELECT 1 FROM chartRating r
        WHERE (r.chartId, r.modeId, r.difficultyId) = (x.chartId, x.modeId, x.difficultyId)
    )
)
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT chartRatingId, chartId, modeId, difficultyId FROM numbered WHERE reserveOnly = 0;

INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, x.chartId, x.versionId
FROM (
    SELECT chartId, versionId, modeId, difficultyId FROM _pro_ratings
    UNION ALL
    SELECT chartId, versionId, modeId, difficultyId FROM _inf_ratings WHERE allocationOrder = 5
) x JOIN chartRating r USING (chartId, modeId, difficultyId)
WHERE NOT EXISTS (
    SELECT 1 FROM _chart_rating_input v WHERE (v.chartId, v.versionId) = (x.chartId, x.versionId)
);

CREATE TEMP VIEW _pro_labels AS
WITH tags(sourceVersion, operationTitle, labelTitle, chartKeys) AS (
    VALUES
      (177, 'INSERT', 'CRAZY', '[3602,3610,3618,3625,3632,3640,3647,3656,3664,3672,3681,3706,3713,3777,3791]'),
      (177, 'INSERT', 'EASY', '[3599,3607,3615,3629,3637,3644,3653,3661,3669,3678,3703,3710,3774,3788]'),
      -- The October 2007 retail catalog lists Clockwork Genesis D4 as Freestyle.
      (177, 'INSERT', 'FREESTYLE', '[3603,3611,3619,3626,3635,3641,3648,3657,3665,3673,3682,3707,3714,3772,3778,3792]'),
      (177, 'INSERT', 'HARD', '[3601,3609,3617,3624,3631,3639,3646,3655,3663,3671,3680,3705,3712,3776,3790]'),
      (177, 'INSERT', 'NIGHTMARE', '[3604,3612,3621,3627,3634,3642,3649,3658,3666,3674,3683,3708,3715,3779,3793]'),
      (177, 'INSERT', 'NORMAL', '[3600,3608,3616,3623,3630,3638,3645,3654,3662,3670,3679,3704,3711,3775,3789]'),
      (178, 'DELETE', 'FREESTYLE', '[3635,3772]'),
      (178, 'DELETE', 'NIGHTMARE', '[3621]'),
      (178, 'INSERT', 'FREESTYLE', '[3633,3770]'),
      (178, 'INSERT', 'HALF-DOUBLE', '[3621,3635,3684,3709,3716,3772]'),
      (178, 'INSERT', 'NIGHTMARE', '[3620]'),
      (179, 'INSERT', 'CRAZY', '[3689,3698,3720]'),
      (179, 'INSERT', 'EASY', '[3686,3695,3717]'),
      (179, 'INSERT', 'FREESTYLE', '[3690,3699,3721]'),
      (179, 'INSERT', 'HALF-DOUBLE', '[3605,3613,3628,3643,3650,3659,3667,3675,3692,3701,3723,3773,3794]'),
      (179, 'INSERT', 'HARD', '[3688,3697,3719]'),
      (179, 'INSERT', 'NIGHTMARE', '[3691,3700,3722]'),
      (179, 'INSERT', 'NORMAL', '[3687,3696,3718]'),
      (180, 'INSERT', 'CRAZY', '[3676]'),
      (180, 'INSERT', 'HALF-DOUBLE', '[7167]'),
      (180, 'INSERT', 'NIGHTMARE', '[3677]')
)
SELECT c.chartId, v.versionId, l.labelId, o.operationId
FROM tags x JOIN _pro_versions v USING (sourceVersion)
CROSS JOIN json_each(x.chartKeys) j JOIN _pro_chart_keys c ON c.sourceKey = j.value
JOIN label l ON l.internalTitle = x.labelTitle JOIN operation o ON o.internalTitle = x.operationTitle;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base) + row_number() OVER (ORDER BY x.chartId, x.labelId),
       x.chartId, x.labelId
FROM (SELECT DISTINCT chartId, labelId FROM _pro_labels) x
WHERE NOT EXISTS (SELECT 1 FROM chartLabel l WHERE (l.chartId, l.labelId) = (x.chartId, x.labelId));

INSERT INTO _chart_label_input (chartLabelId, versionId, operationId, internalDescription)
SELECT l.chartLabelId, x.versionId, x.operationId, NULL
FROM _pro_labels x JOIN chartLabel l USING (chartId, labelId);

-- Team Infinity v1.09, "Pro 2 Revivals": match the listed slots to local
-- chart IDs in the same Arcade cut, including the two-player routines.
-- https://archive.org/download/piuinfinityupdates/PiUInf%20Changelogs.txt
-- r14 is the final modeled PRO 2 snapshot for the slots not placed at r6.
-- v1.03 models the absence at entry into Infinity. Do not backfill PRO 2
-- ratings from the v1.09 roster or include any unlisted charts.
CREATE TEMP TABLE _pro2_revivals(songId INTEGER PRIMARY KEY, chartKeys TEXT NOT NULL);
INSERT INTO _pro2_revivals VALUES
    (553, '[3802,3803,3804,3805,3806,3807,3808,3809]'), -- Bang the Bass
    (560, '[3867,3868,3869,3870,3871,3872,3873]'),      -- Electrock
    (565, '[3918,3919,3920,3921,3922,3923,3924]'),      -- King of the Beats
    (566, '[3925,3926,3927,3928,3929,3930]'),           -- Man Vs. Mountain
    (568, '[3940,3941,3942,3943,3944,3945,3946]'),      -- Memory
    (569, '[3947,3948,3949,3950,3951,3952]'),           -- Mind Your Matter
    (570, '[3956,3957,3958,3959,3960,3961]'),           -- Power Trip
    (573, '[4005,4006,4007,4008,4009,4010]'),           -- Smart Optics
    (575, '[4032,4033,4034,4035,4036,4037]'),           -- Swing the House
    (578, '[4067,4068,4069,4070,4071,4072,4073,4074]'); -- We Are Loud

CREATE TEMP VIEW _pro2_revived_charts AS
SELECT c.chartId FROM _pro2_revivals x CROSS JOIN json_each(x.chartKeys) j
JOIN chart c ON c.chartId = j.value AND c.songId = x.songId;

CREATE TEMP VIEW _pro2_revival_boundary AS
SELECT v.versionId, o.operationId
FROM _inf_versions v JOIN operation o ON o.internalTitle = 'DELETE'
WHERE v.patch = 'v1.03';

INSERT INTO songVersion (songId, versionId, operationId)
SELECT x.songId, v.versionId, o.operationId
FROM _pro2_revivals x LEFT JOIN _pro2_july_rosters s USING (songId)
JOIN _pro_versions v ON v.sourceVersion = CASE WHEN s.songId IS NOT NULL THEN 180 ELSE 182 END
JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT x.songId, b.versionId, b.operationId
FROM _pro2_revivals x CROSS JOIN _pro2_revival_boundary b;

INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT x.chartId, v.versionId, o.operationId
FROM _pro2_revived_charts x LEFT JOIN _pro2_july_charts s USING (chartId)
JOIN _pro_versions v ON v.sourceVersion = CASE WHEN s.chartId IS NOT NULL THEN 180 ELSE 182 END
JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT x.chartId, b.versionId, b.operationId
FROM _pro2_revived_charts x CROSS JOIN _pro2_revival_boundary b;

UPDATE songVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.09')
  AND songId IN (SELECT songId FROM _pro2_revivals);

UPDATE _chart_availability_input
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.09')
  AND chartId IN (SELECT chartId FROM _pro2_revived_charts);

DROP VIEW _pro2_revival_boundary;
DROP VIEW _pro2_revived_charts;
DROP TABLE _pro2_revivals;

-- Existing display assets, not evidence of an artwork or tempo change.
CREATE TEMP VIEW _pro_song_metadata AS
SELECT e.songId, e.versionId, s.internalTitle
FROM songVersion e JOIN _pro_versions v USING (versionId) JOIN song s USING (songId)
JOIN operation o USING (operationId)
WHERE o.internalTitle <> 'UPDATE' AND e.songId <> 15;

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY x.songId),
       x.songId, l.languageId, x.internalTitle
FROM _pro_song_metadata x JOIN language l ON l.internalTitle = 'English'
WHERE NOT EXISTS (
    SELECT 1 FROM songTitle t WHERE (t.songId, t.languageId, t.title) = (x.songId, l.languageId, x.internalTitle)
);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, x.versionId
FROM _pro_song_metadata x JOIN songTitle t ON (t.songId, t.title) = (x.songId, x.internalTitle)
JOIN language l USING (languageId) WHERE l.internalTitle = 'English';
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, x.versionId FROM _pro_song_metadata x JOIN songBpm b USING (songId)
-- Smells Like A Chocolate also has a rounded-differently Fiesta EX row.
-- Reuse the Infinity display value as the fallback, not as a dated rerate.
WHERE b.songId <> 204 OR b.songBpmId = 5195;
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, c.songId, x.versionId FROM _pro_song_metadata x JOIN songCategory c USING (songId);
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, x.versionId, o.operationId, NULL
FROM _pro_song_metadata x JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle = 'EXISTS';

-- Preserve both localized Ignition Starts titles and the display assets
-- selected for that cut in Infinity v1.10.
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT e.songTitleId, e.songId, e.languageId, v.versionId
FROM songTitleVersion e JOIN _inf_versions i USING (versionId) JOIN _pro_versions v ON v.patch = 'Initial'
WHERE e.songId = 15 AND i.patch = 'v1.10';
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT e.songBpmId, e.songId, v.versionId
FROM songBpmVersion e JOIN _inf_versions i USING (versionId) JOIN _pro_versions v ON v.patch = 'Initial'
WHERE e.songId = 15 AND i.patch = 'v1.10';
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT e.songCategoryId, e.songId, v.versionId
FROM songCategoryVersion e JOIN _inf_versions i USING (versionId) JOIN _pro_versions v ON v.patch = 'Initial'
WHERE e.songId = 15 AND i.patch = 'v1.10';
INSERT INTO songCardVersion (songCardId, versionId, operationId)
SELECT e.songCardId, v.versionId, e.operationId
FROM songCardVersion e JOIN songCard c USING (songCardId)
JOIN _inf_versions i USING (versionId) JOIN _pro_versions v ON v.patch = 'Initial'
WHERE c.songId = 15 AND i.patch = 'v1.10';

-- The old output retained no unresolved external ID. Now that the older
-- events are mapped, these are removals of known objects, not debut rows.
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, NULL
FROM _pro_oasis s JOIN _inf_versions v ON v.patch = 'v1.03'
JOIN operation o ON o.internalTitle = 'DELETE';

INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId,
       NULL
FROM _pro_new_chart_ids c JOIN _inf_versions v ON v.patch = 'v1.03'
JOIN operation o ON o.internalTitle = 'DELETE';

UPDATE mix SET parentMixId = (SELECT mixId FROM _pro_versions WHERE sourceVersion = 182)
WHERE internalTitle = 'Infinity';
UPDATE version SET parentVersionId = (SELECT versionId FROM _pro_versions WHERE sourceVersion = 182)
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03');

-- Drop the boundary appearance when it is already inherited. Keep genuine
-- transition events and notes. In particular, the two PRO 2 r6 removals
-- (#3672/#3674) make their Infinity v1.03 REVIVE events meaningful.
CREATE TEMP VIEW _pro_tail_songs AS
SELECT songId FROM (
    SELECT e.songId, o.internalTitle, row_number() OVER (PARTITION BY e.songId ORDER BY v.sourceVersion DESC) AS nearest
    FROM songVersion e JOIN _pro_versions v USING (versionId) JOIN operation o USING (operationId)
) WHERE nearest = 1 AND internalTitle <> 'DELETE';
CREATE TEMP VIEW _pro_tail_charts AS
SELECT chartId FROM (
    SELECT e.chartId, o.internalTitle, row_number() OVER (PARTITION BY e.chartId ORDER BY v.sourceVersion DESC) AS nearest
    FROM _chart_availability_input e JOIN _pro_versions v USING (versionId) JOIN operation o USING (operationId)
) WHERE nearest = 1 AND internalTitle <> 'DELETE';

DELETE FROM songVersion
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
  AND songId IN (SELECT songId FROM _pro_tail_songs) AND internalDescription IS NULL
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS'));
DELETE FROM _chart_availability_input
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
  AND chartId IN (SELECT chartId FROM _pro_tail_charts) AND internalDescription IS NULL
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS'));

UPDATE songVersion SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS')
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
  AND songId IN (SELECT songId FROM _pro_tail_songs)
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS'));
UPDATE _chart_availability_input SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS')
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
  AND chartId IN (SELECT chartId FROM _pro_tail_charts)
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS'));

-- These three comments describe the already recorded R5 changes,
-- not a second switch to Half-Double in Infinity.
DELETE FROM _chart_availability_input
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
  AND chartId IN (3621, 3635, 3772)
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS');

-- The new positive predecessors are not debuts in Infinity, even where
-- the partial Pump Out index only shows them in v1.09/v1.10. Preserve
-- chart-level notes, unlock changes, and genuine removal/return records.
DELETE FROM songVersion
WHERE versionId IN (SELECT versionId FROM _inf_versions)
  AND songId IN (SELECT songId FROM _pro_additional_songs)
  AND songId IN (SELECT songId FROM _pro_tail_songs)
  AND internalDescription IS NULL
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS','EXISTS'));
DELETE FROM _chart_availability_input
WHERE versionId IN (SELECT versionId FROM _inf_versions)
  AND chartId IN (SELECT chartId FROM _pro_additional_charts)
  AND chartId IN (SELECT chartId FROM _pro_tail_charts)
  AND internalDescription IS NULL
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS','EXISTS'));
-- Keep notes on inherited charts without implying a new debut.
UPDATE _chart_availability_input SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS')
WHERE versionId IN (SELECT versionId FROM _inf_versions)
  AND chartId IN (SELECT chartId FROM _pro_slot_matches)
  AND internalDescription IS NOT NULL
  AND operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT', 'CROSS'));
-- These menu observations carry no new description. Inherit the
-- original PRO move notes instead of shadowing them with NULL.
DELETE FROM _chart_availability_input
WHERE versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.10')
  AND chartId IN (3621, 3635) AND internalDescription IS NULL
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'EXISTS');

-- Existing late Arcade patterns that match the v1.10 menu's extra slots.
-- These other-mix patterns predate the final Infinity release. Match by
-- cut/mode/slot, not by note grids. The existing J. Dread D17 and D18
-- occupy different slots; Cashew is the only local two-pad candidate with
-- the displayed credit. Treat its C/DP -> R15 as a mode/rating observation.
-- https://youtu.be/GEkpgQFkJPo?t=568 (Heel and Toe, incl. page 2 at 570)
-- https://youtu.be/GEkpgQFkJPo?t=583 (Ladybug) and ?t=590 (Monolith)
CREATE TEMP TABLE _inf_late_slots(
    chartId INTEGER PRIMARY KEY, songId INTEGER NOT NULL,
    mode TEXT NOT NULL, level INTEGER NOT NULL
);
INSERT INTO _inf_late_slots VALUES
    (1613, 275, 'S', 17), (1614, 275, 'D', 11), (1615, 275, 'R', 15),
    (1567, 268, 'D', 13), (1571, 268, 'S', 13), -- separate from the inherited D13
    (1542, 264, 'D', 18), (1546, 264, 'S', 16);

INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT c.chartId, v.versionId, o.operationId
FROM _inf_late_slots x JOIN chart c USING (chartId, songId)
JOIN _inf_versions v ON v.patch = 'v1.10'
JOIN operation o ON o.internalTitle = 'CROSS';

CREATE TEMP VIEW _slot_ratings AS
WITH scores(chartId, versionId, mode, level) AS (
    SELECT x.chartId, v.versionId, x.mode, x.level
    FROM _pro_slot_matches x JOIN _pro_versions v USING (sourceVersion)
    UNION ALL
    -- Coming Out's PRO 2 recording shows R6; it does not date that rating
    -- to the r6 revision, nor change the v1.03 DELETE/v1.09 REVIVE.
    -- https://youtu.be/5aOrTbYFPMI
    SELECT 3622, versionId, 'R', 6 FROM _pro_versions WHERE sourceVersion = 182
    UNION ALL
    -- Virtual Emotion Nightmare keeps its ID across PRO 1 D13 and PRO 2
    -- D12. The recording gives the two mixes, not the exact rerate patch.
    -- https://youtu.be/_J0-3rqsRT8
    SELECT 3757, versionId, 'D', 12 FROM _pro_versions WHERE sourceVersion = 182
    UNION ALL
    SELECT x.chartId, v.versionId, x.mode, x.level
    FROM _inf_late_slots x JOIN chart c USING (chartId, songId)
    JOIN _inf_versions v ON v.patch = 'v1.10'
)
SELECT x.chartId, x.versionId, m.modeId, d.difficultyId FROM scores x
JOIN mode m ON m.internalAbbreviation = x.mode
JOIN difficulty d ON d.value = x.level;

-- Preserve the existing rating IDs; don't write the old placeholders.
WITH reserved(chartId, mode) AS (
    SELECT chartId, mode FROM _pro_slot_matches
    UNION ALL
    SELECT j.value ->> 0, j.value ->> 1
    FROM json_each('[[1085,"S"],[2139,"S"],[2215,"S"],[4228,"S"],[4257,"S"],
                     [4258,"D"],[4274,"S"],[4275,"D"],[4276,"S"]]') j
), candidates(chartId, modeId, difficultyId, reserveOnly) AS (
    SELECT DISTINCT chartId, modeId, difficultyId, 0 FROM _slot_ratings
    UNION ALL
    SELECT x.chartId, m.modeId, d.difficultyId, 1
    FROM reserved x JOIN mode m ON m.internalAbbreviation = x.mode
    JOIN difficulty d ON d.internalTitle = '??'
), numbered AS (
    SELECT (SELECT max(chartRatingId) FROM chartRating)
           + row_number() OVER (ORDER BY x.chartId, x.modeId, x.difficultyId) AS chartRatingId,
           x.chartId, x.modeId, x.difficultyId, x.reserveOnly
    FROM candidates x
    WHERE NOT EXISTS (
        SELECT 1 FROM chartRating r
        WHERE (r.chartId, r.modeId, r.difficultyId) = (x.chartId, x.modeId, x.difficultyId)
    )
)
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT chartRatingId, chartId, modeId, difficultyId FROM numbered WHERE reserveOnly = 0;
INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, x.chartId, x.versionId
FROM _slot_ratings x JOIN chartRating r USING (chartId, modeId, difficultyId);

-- Inherit the latest numerical PRO rating into Infinity where the same
-- pattern is known and no dated Infinity rating overrides it.
-- Eternus Normal uses the pre-release S4 before the documented r12 S5.
-- Hell Flame Hard uses the nearest known S8 as an estimate for r6, not
-- as evidence that the documented r12 rerate was already in effect.
-- https://www.piu-pro.com/2010/02/piu-pro-2-more-songs-revealed.html
-- https://youtu.be/5aOrTbYFPMI https://youtu.be/IVSfzK0XUVw
-- https://youtu.be/2l_VQZhWFhw https://youtu.be/lt3PnJa6dE4
CREATE TEMP VIEW _numeric_rating_backfills AS
WITH early_pro(chartId, sourceVersion, mode, level) AS (
    VALUES (3622, 180, 'R', 6), (3875, 180, 'S', 4), (3913, 180, 'S', 8),
           (3880, 181, 'HDB', 10),
           (4073, 182, 'HDB', 10), (4074, 182, 'R', 13)
), early_full_songs(chartId, mode, level) AS (
    -- Reconstruct from the same modeled slots in v1.09. The first three
    -- also match the ratings on their earlier Fiesta-family records.
    VALUES (1085, 'S', 18), (2139, 'S', 12), (2215, 'S', 14),
           (4228, 'S', 18), (4257, 'S', 8), (4258, 'D', 9),
           (4274, 'S', 21), (4275, 'D', 24), (4276, 'S', 18)
), ratings(chartId, versionId, mode, level) AS (
    SELECT x.chartId, v.versionId, x.mode, x.level
    FROM early_pro x JOIN _pro_versions v USING (sourceVersion)
    UNION ALL
    SELECT x.chartId, v.versionId, x.mode, x.level
    FROM early_full_songs x JOIN _inf_versions v ON v.patch = 'v1.03'
)
SELECT x.chartId, x.versionId, m.modeId, d.difficultyId
FROM ratings x JOIN mode m ON m.internalAbbreviation = x.mode
JOIN difficulty d ON d.value = x.level;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.modeId, x.difficultyId),
       x.chartId, x.modeId, x.difficultyId
FROM (SELECT DISTINCT chartId, modeId, difficultyId FROM _numeric_rating_backfills) x
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r
    WHERE (r.chartId, r.modeId, r.difficultyId) = (x.chartId, x.modeId, x.difficultyId)
);
INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, x.chartId, x.versionId
FROM _numeric_rating_backfills x JOIN chartRating r USING (chartId, modeId, difficultyId);
DROP VIEW _numeric_rating_backfills;

CREATE TEMP VIEW _slot_labels AS
SELECT x.chartId, v.versionId, l.labelId
FROM _pro_slot_matches x JOIN _pro_versions v USING (sourceVersion)
JOIN label l ON l.internalTitle = x.slotLabel
UNION ALL
SELECT 4073, v.versionId, l.labelId
FROM _pro_versions v JOIN label l ON l.internalTitle = 'HALF-DOUBLE' WHERE v.patch = 'r14'
UNION ALL
SELECT 1615, v.versionId, l.labelId
FROM _inf_versions v JOIN label l ON l.internalTitle = 'TWO PLAYERS' WHERE v.patch = 'v1.10';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base)
       + row_number() OVER (ORDER BY x.chartId, x.labelId), x.chartId, x.labelId
FROM (SELECT DISTINCT chartId, labelId FROM _slot_labels) x
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel l WHERE (l.chartId, l.labelId) = (x.chartId, x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _slot_labels x JOIN chartLabel l USING (chartId, labelId)
JOIN operation o ON o.internalTitle = 'INSERT';

DROP VIEW _slot_labels;
DROP VIEW _slot_ratings;
DROP TABLE _inf_late_slots;
DROP TABLE _pro_slot_matches;

-- Existing Infinity self/ancestor rows are already valid. Only extend
-- them with the six newly linked ancestors and index the PRO versions.
WITH RECURSIVE roots(versionId) AS (
    SELECT versionId FROM _pro_versions
    UNION ALL SELECT versionId FROM _inf_versions
), ancestors(versionId, ancestorId, sortOrder, ancestorSortOrder) AS (
    SELECT v.versionId, v.versionId, v.sortOrder, v.sortOrder FROM roots JOIN version v USING (versionId)
    UNION ALL
    SELECT a.versionId, p.versionId, a.sortOrder, p.sortOrder
    FROM ancestors a JOIN version cur ON cur.versionId = a.ancestorId
    JOIN version p ON p.versionId = cur.parentVersionId
)
INSERT INTO _derived_versionAncestor (versionId, ancestorId, sortOrder, ancestorSortOrder)
SELECT a.versionId, a.ancestorId, a.sortOrder, a.ancestorSortOrder
FROM ancestors a JOIN _pro_versions p ON p.versionId = a.ancestorId;

-- Fill documented slots that the partial catalogs omit. Keep the original
-- chart when its cut, mode and role match an earlier candidate; a rating
-- difference alone is not a replacement. These are baseline placements,
-- not claims about the exact first build or an independent Infinity rerate.
-- Retail PRO: https://web.archive.org/web/20071016043837id_/http://media.rhythmatic.net:80/archive/Pump%20Pro/prosonglist-final.htm
-- Another Truth Easy: https://youtu.be/PcBCRRbQZOA and
-- https://pumpout.anyhowstep.com/charts/3127 (explicit crossover; PRACTICE
-- is recorded in Infinity, not in PRO). Turkey March Easy has the same
-- crossover evidence: https://pumpout.anyhowstep.com/charts/3152.
CREATE TEMP TABLE _gap_slots(
    chartId INTEGER PRIMARY KEY, patch TEXT NOT NULL,
    mode TEXT NOT NULL, level INTEGER NOT NULL, slot TEXT
);
INSERT INTO _gap_slots VALUES
    (3127,'Initial','S',1,'EASY'), (158,'Initial','S',4,'NORMAL'), -- Another Truth
    (159,'Initial','S',6,'HARD'), (161,'Initial','S',12,'CRAZY'),
    (154,'Initial','D',7,'FREESTYLE'), (155,'Initial','D',12,'NIGHTMARE'),
    (3189,'Initial','S',4,'NORMAL'), (285,'Initial','S',7,'HARD'), -- Csikos Post
    (287,'Initial','S',11,'CRAZY'), (282,'Initial','D',7,'FREESTYLE'),
    (3191,'Initial','D',12,'NIGHTMARE'),
    (5014,'Initial','S',4,'NORMAL'), (2486,'Initial','S',6,'HARD'), -- D Gang
    (2485,'Initial','S',9,'CRAZY'), -- #2487 is the explicitly modified Fiesta Normal
    (2489,'Initial','D',7,'FREESTYLE'),
    (437,'Initial','S',4,'NORMAL'), (434,'Initial','S',8,'HARD'), -- Monkey Fingers
    (435,'Initial','S',10,'CRAZY'), (3522,'Initial','D',6,'FREESTYLE'),
    (436,'Initial','D',10,'NIGHTMARE'),
    (45,'Initial','S',5,'NORMAL'), (46,'Initial','S',8,'HARD'), -- Mr. Larpus
    (47,'Initial','S',10,'CRAZY'), (50,'Initial','D',9,'FREESTYLE'),
    (51,'Initial','D',11,'NIGHTMARE'),
    -- The six PRO-tagged Summer slots are distinct from the Infinity set.
    (5169,'Initial','S',1,'EASY'), (5170,'Initial','S',4,'NORMAL'),
    (5171,'Initial','S',7,'HARD'), (5172,'Initial','S',13,'CRAZY'),
    (5173,'Initial','D',8,'FREESTYLE'), (5174,'Initial','D',13,'NIGHTMARE'),
    (3152,'Initial','S',1,'EASY'), (71,'Initial','S',7,'HARD'), -- Turkey March
    (72,'Initial','S',10,'CRAZY'), (74,'Initial','D',8,'FREESTYLE'),
    (75,'Initial','D',12,'NIGHTMARE'),
    (3227,'Initial','S',4,'NORMAL'), (230,'Initial','S',8,'HARD'), -- Winter
    (231,'Initial','S',11,'CRAZY'), (232,'Initial','D',9,'FREESTYLE'),
    (234,'Initial','D',12,'NIGHTMARE'),
    (106,'Initial','S',6,'HARD'), (107,'Initial','S',10,'CRAZY'), -- Hypnosis
    (104,'Initial','D',7,'FREESTYLE'), (105,'Initial','D',10,'NIGHTMARE');

-- PRO 2 ordinary slots paired with their distinct Infinity counterparts.
-- Where the July developer roster already identifies the song, reconstruct
-- its ordinary roster at r6, the first modeled PRO 2 snapshot. Keep later
-- unlock observations and nonstandard slots without a dated introduction
-- at r14. No r6 claim is made for the two songs known from later unlocks.
-- https://web.archive.org/web/20100725092009/http://www.piupro.com/page/arcade/pump-it-up-pro-2/#song_list
-- https://www.youtube.com/@vkimroyal (paired PRO 2 / Infinity footage)
-- Do not include the disputed Dawgs/Rainspark Routine matches.
-- Coalesce Hard S6 is a recorded PRO 2 baseline, not a dated r6 rerate.
-- https://youtu.be/48UXxctNfC0
WITH rosters(songId, patch, slots) AS (
    VALUES
      (202,'r6','[[3796,"HARD",7],[3797,"CRAZY",11],[3798,"FREESTYLE",8],[3799,"NIGHTMARE",13],[3800,"HALF-DOUBLE",7]]'),
      (279,'r6','[[3810,"EASY",1],[3811,"NORMAL",3],[3812,"HARD",5],[3813,"CRAZY",10],[3814,"FREESTYLE",6],[3815,"NIGHTMARE",10]]'),
      (554,'r14','[[3817,"EASY",1],[3818,"NORMAL",5],[3819,"HARD",9],[3820,"CRAZY",14],[3821,"FREESTYLE",10],[3822,"NIGHTMARE",15],[3824,"ANOTHER FREESTYLE",11]]'),
      (555,'r6','[[3825,"EASY",1],[3826,"NORMAL",3],[3827,"HARD",6],[3828,"CRAZY",11],[3829,"FREESTYLE",5],[3830,"NIGHTMARE",11],[3831,"HALF-DOUBLE",1]]'),
      (556,'r6','[[3833,"EASY",1],[3834,"NORMAL",3],[3835,"HARD",6],[3836,"CRAZY",10],[3837,"FREESTYLE",6],[3838,"NIGHTMARE",10],[3839,"HALF-DOUBLE",8]]'),
      (557,'r6','[[3841,"EASY",1],[3842,"NORMAL",3],[3843,"HARD",5],[3844,"CRAZY",10],[3845,"FREESTYLE",2],[3846,"NIGHTMARE",10]]'),
      (558,'r14','[[3847,"EASY",1],[3848,"NORMAL",2],[3849,"HARD",6],[3850,"CRAZY",10],[3851,"FREESTYLE",4],[3852,"NIGHTMARE",12]]'),
      (559,'r6','[[3853,"EASY",1],[3854,"NORMAL",3],[3855,"HARD",6],[3856,"CRAZY",11],[3857,"FREESTYLE",3],[3858,"NIGHTMARE",9]]'),
      (208,'r6','[[3860,"EASY",1],[3861,"NORMAL",7],[3862,"HARD",10],[3863,"CRAZY",13],[3864,"FREESTYLE",9],[3865,"NIGHTMARE",15]]'),
      (201,'r6','[[3882,"HARD",8],[3883,"CRAZY",11],[3884,"FREESTYLE",8],[3885,"NIGHTMARE",11],[3886,"HALF-DOUBLE",10]]'),
      (563,'r6','[[3896,"EASY",1],[3897,"NORMAL",3],[3898,"HARD",6],[3899,"CRAZY",11],[3900,"FREESTYLE",7],[3901,"NIGHTMARE",13],[3902,"HALF-DOUBLE",8]]'),
      (269,'r6','[[3904,"EASY",1],[3905,"NORMAL",4],[3906,"HARD",10],[3907,"CRAZY",14],[3909,"FREESTYLE",9],[3910,"NIGHTMARE",15]]'),
      (567,'r6','[[3932,"EASY",1],[3933,"NORMAL",4],[3934,"HARD",7],[3935,"CRAZY",9],[3936,"FREESTYLE",3],[3937,"NIGHTMARE",11],[3938,"HALF-DOUBLE",10]]'),
      (205,'r6','[[3953,"CRAZY",12],[3954,"NIGHTMARE",12],[3955,"HALF-DOUBLE",11]]'),
      (276,'r6','[[3962,"EASY",1],[3963,"NORMAL",3],[3964,"HARD",7],[3965,"CRAZY",10],[3966,"FREESTYLE",6],[3967,"NIGHTMARE",11],[3968,"HALF-DOUBLE",11]]'),
      (207,'r6','[[3973,"NORMAL",3],[3974,"HARD",7],[3975,"CRAZY",10],[3976,"FREESTYLE",6],[3977,"NIGHTMARE",11]]'),
      (571,'r14','[[3979,"EASY",1],[3980,"NORMAL",5],[3981,"HARD",8],[3982,"CRAZY",10],[3983,"FREESTYLE",8],[3984,"NIGHTMARE",11]]'),
      (572,'r6','[[3986,"EASY",1],[3987,"NORMAL",6],[3988,"HARD",9],[3989,"CRAZY",11],[3990,"FREESTYLE",8],[3991,"NIGHTMARE",14]]'),
      (270,'r6','[[3993,"NORMAL",4],[3994,"HARD",6],[3995,"CRAZY",11],[3996,"FREESTYLE",7],[3997,"NIGHTMARE",10]]'),
      (266,'r6','[[3999,"EASY",1],[4001,"HARD",8],[4002,"CRAZY",13],[4003,"FREESTYLE",8],[4004,"NIGHTMARE",15]]'),
      (204,'r6','[[4011,"NORMAL",4],[4012,"HARD",6],[4013,"CRAZY",12],[4014,"FREESTYLE",2],[4015,"NIGHTMARE",9]]'),
      (574,'r6','[[4018,"EASY",1],[4019,"NORMAL",3],[4020,"HARD",7],[4021,"CRAZY",11],[4022,"FREESTYLE",7],[4023,"NIGHTMARE",12]]'),
      (280,'r6','[[4024,"EASY",1],[4025,"NORMAL",4],[4026,"HARD",7],[4027,"CRAZY",12],[4028,"FREESTYLE",9],[4029,"NIGHTMARE",11],[4030,"HALF-DOUBLE",8]]'),
      (576,'r6','[[4045,"EASY",1],[4046,"NORMAL",4],[4047,"HARD",8],[4048,"CRAZY",10],[4049,"FREESTYLE",4],[4050,"NIGHTMARE",13]]'),
      (577,'r6','[[4052,"EASY",1],[4053,"NORMAL",3],[4054,"HARD",7],[4055,"CRAZY",12],[4056,"FREESTYLE",7],[4057,"NIGHTMARE",10]]'),
      (271,'r6','[[4060,"EASY",1],[4061,"NORMAL",2],[4062,"HARD",6],[4063,"CRAZY",10],[4064,"FREESTYLE",3],[4065,"NIGHTMARE",10]]'),
      (200,'r6','[[4075,"EASY",1],[4076,"NORMAL",4],[4077,"HARD",7],[4078,"CRAZY",13],[4079,"FREESTYLE",10],[4080,"NIGHTMARE",14],[4081,"HALF-DOUBLE",14]]'),
      (203,'r6','[[4082,"EASY",1],[4083,"NORMAL",4],[4084,"HARD",7],[4085,"CRAZY",11],[4086,"FREESTYLE",7],[4087,"NIGHTMARE",10]]')
), slots AS (
    SELECT c.chartId, r.patch, j.value ->> 1 AS slot, j.value ->> 2 AS level
    FROM rosters r CROSS JOIN json_each(r.slots) j
    JOIN chart c ON c.chartId = j.value ->> 0 AND c.songId = r.songId
)
INSERT INTO _gap_slots
SELECT chartId, CASE WHEN slot = 'HALF-DOUBLE' THEN 'r14' ELSE patch END,
       CASE WHEN slot = 'HALF-DOUBLE' THEN 'HDB'
            WHEN slot IN ('FREESTYLE', 'NIGHTMARE', 'ANOTHER FREESTYLE') THEN 'D' ELSE 'S' END,
       level, CASE WHEN slot = 'ANOTHER FREESTYLE' THEN 'FREESTYLE' ELSE slot END
FROM slots;

-- The pre-v1.03 Full Song menu shows the five Monkey Fingers slots and
-- one Smells Like A Chocolate slot. Match the count/lineup to the later
-- Full Song roster and use its known ratings; don't copy Arcade charts.
-- https://youtu.be/JhYa-8Pgqmo?t=15 and https://youtu.be/JhYa-8Pgqmo?t=18
INSERT INTO _gap_slots VALUES
    (4262,'v1.03','S',5,NULL), (4263,'v1.03','S',8,NULL), (4264,'v1.03','S',16,NULL),
    (4265,'v1.03','D',9,NULL), (4266,'v1.03','D',17,NULL), (4273,'v1.03','S',16,NULL);

-- These observed slots have no matching physical chart in the local
-- owner/mode/credit pool. In particular, Turkey March #3150 is a Routine
-- and Pop The Track #1231 is credited to HP, not ANDAMIRO.
-- https://youtu.be/Pc9tIVP4CZ0 (Turkey March R5)
-- https://youtu.be/GEkpgQFkJPo?t=1020 (Pop The Track v1.10)
-- https://youtu.be/faBRhTb8fXI and https://youtu.be/_Ngq08GQuDI
-- (Miss S' Story's PRO slots, separate from the older arcade charts).
-- Retail Easy recordings: https://youtu.be/8kAWgJDGJPE (Csikos Post),
-- https://youtu.be/TWY2wLXcvXw (D Gang), https://youtu.be/-5wzjCpgbcs (Monkey Fingers),
-- https://youtu.be/tshC_usHlWo (Mr. Larpus), https://youtu.be/iZjfYwVQLpI (Winter),
-- https://youtu.be/DnbmAMGyHQM (Dance Vibrations; separate from Normal #3623
-- and the NX2 Normal/performance #789). Turkey March Normal is shown in
-- https://youtu.be/flajQ9VC9X4; do not backdate the later Fiesta EX S3.
CREATE TEMP TABLE _gap_new_charts AS
WITH observed(songId, patch, mode, level, slot, maker) AS (
    VALUES (10,'R5','HDB',13,'HALF-DOUBLE','N. PSYHOGIOS'),
           (10,'Initial','S',4,'NORMAL',NULL),
           (7,'Initial','S',1,'EASY',NULL),
           (34,'Initial','S',1,'EASY',NULL),
           (41,'Initial','S',1,'EASY',NULL),
           (65,'Initial','S',1,'EASY',NULL),
           (127,'Initial','S',1,'EASY',NULL),
           (431,'Initial','S',1,'EASY',NULL),
           (210,'v1.10','R',13,'TWO PLAYERS','ANDAMIRO'),
           (435,'Encore','S',1,'EASY',NULL),
           (435,'Encore','D',11,'NIGHTMARE',NULL)
)
SELECT x.*, (SELECT max(chartId) FROM chart)
    + row_number() OVER (ORDER BY x.songId,x.mode,x.level) AS chartId
FROM observed x;
INSERT INTO chart (chartId, songId) SELECT chartId, songId FROM _gap_new_charts;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT x.chartId, s.stepmakerId, 0, ''
FROM _gap_new_charts x JOIN stepmaker s ON s.internalTitle = x.maker COLLATE NOCASE;
INSERT INTO _gap_slots SELECT chartId, patch, mode, level, slot FROM _gap_new_charts;
-- D Gang's two returning S4s are distinct. Its PRO-only Easy S1 does
-- not fill either slot and stays absent after the Infinity boundary.
INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT x.chartId, v.versionId, o.operationId FROM _gap_new_charts x
JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE x.songId = 431 AND x.patch = 'Initial' AND x.slot = 'EASY';
DROP TABLE _gap_new_charts;

-- Two distinct local chart IDs, assigned after the earlier allocations.
-- Pop The Track: both S17s are marked NEW; #5055 is ZELLLOOO, the
-- other is Valex (simfile and Valex's Miniature 5-Arrow Adventure).
-- https://youtu.be/GEkpgQFkJPo?t=1016
-- https://github.com/thedaryen/PIU-Simfiles/tree/8e396434d42000249c187edc0aa8cf7a3915bb9a
-- Ladybug: v1.09 shows G. Marchan's R13 only. v1.10 shows both,
-- and the Routine List identifies the second as 2-player MAXANGEL.
-- https://youtu.be/DUmMP57QriU?t=1503 https://youtu.be/GEkpgQFkJPo?t=583
-- https://docs.google.com/spreadsheets/d/1eUh3ItI9er1Pxj4TMNMOYuotetDoRsrsgu1TmKPdEGA/edit#range=A68:G69
CREATE TEMP TABLE _inf_v110_cabinet_slots AS
WITH slots(songId, mode, level, slot, maker) AS (
    VALUES (210, 'S', 17, NULL, 'Valex'),
           (268, 'R', 13, 'TWO PLAYERS', 'MAXANGEL')
)
SELECT (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY x.songId) AS chartId,
       x.songId, v.versionId, m.modeId, d.difficultyId, l.labelId, a.stepmakerId
FROM slots x JOIN _inf_versions v ON v.patch = 'v1.10'
JOIN mode m ON m.internalAbbreviation = x.mode JOIN difficulty d ON d.value = x.level
LEFT JOIN label l ON l.internalTitle = x.slot JOIN stepmaker a ON a.internalTitle = x.maker;

INSERT INTO chart (chartId, songId) SELECT chartId, songId FROM _inf_v110_cabinet_slots;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT chartId, stepmakerId, 0, '' FROM _inf_v110_cabinet_slots;
INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT x.chartId, x.versionId, o.operationId
FROM _inf_v110_cabinet_slots x JOIN operation o ON o.internalTitle = 'INSERT';

-- Restore the omitted PRO/PRO 2 Arcade songs without leaking availability
-- into Infinity. The July PRO 2 catalogue lists Utopia and Go as returning
-- songs and explicitly includes all twelve Encore songs (Danford, comment 82).
-- The boundary is a modelled non-carryover, not a dated cabinet removal.
-- https://web.archive.org/web/20100725092009id_/http://www.piupro.com/page/arcade/pump-it-up-pro-2/#comment-82
-- https://web.archive.org/web/20081024202313id_/http://www.piupro.com:80/page/pump-it-up-pro-encore/
-- http://www.piu-pro.com/2008/07/pump-it-up-pro-patch-r5.html
-- Arcade artwork: https://archive.org/details/pump-it-up-pro-2-ac_202411
-- Back in Boogie Town uses the surviving JazzCat artwork; the earlier
-- Beat Bender credit does not establish a separate card.
CREATE TEMP TABLE _pro_catalog_songs AS
WITH catalog(entry, songId, title, patch, artist, guest, bpmMin, bpmMax, cardFile) AS (
    VALUES
      (1, 763, 'Radetzky Can Can', 'Encore', NULL, NULL, 197, 197, NULL),
      (2, NULL, 'Epilogue', 'Encore', 'When Machines Dream', NULL, 128, 128, 'PE53.png'),
      (3, NULL, 'Euphoria', 'Encore', 'KaW', 'Smiley', 70, 140, 'PE54.png'),
      (4, NULL, 'London Bridge', 'Encore', 'SCI Guyz', NULL, 76, 142, 'PE57.png'),
      (5, NULL, 'Style On My Speed Dial', 'Encore', 'OscillatorX', NULL, 136, 136, 'PE60.png'),
      (6, NULL, 'Tension', 'Encore', 'Inspector K', NULL, 90, 180, 'PE61.png'),
      (7, NULL, 'Tribal Style', 'Encore', 'KaW', NULL, 138, 138, 'PE62.png'),
      (8, 277, 'Utopia', 'Initial', NULL, NULL, 166, 166, NULL),
      (9, 426, 'Go', 'Initial', NULL, NULL, 138, 138, NULL),
      (10, NULL, 'Cosmic Unconsciousness', 'r6', 'When Machines Dream', NULL, 154, 154, 'PE315.png'),
      (11, NULL, 'Cowgirl', 'r6', 'Bambee', NULL, 138, 138, 'PE316.png'),
      (12, NULL, 'Unlikely (Stay With Me)', 'r6', 'Celldweller', NULL, 99.98, 99.98, 'PE383.png'),
      (13, NULL, 'Closer to Heaven', 'r6', 'MePuma', NULL, 140, 140, 'PE312.png'),
      (14, NULL, 'Back in Boogie Town', 'r6', 'Piotr ''JazzCat'' Pacyna', NULL, 115, 115, 'PE304.png'),
      (15, NULL, 'Poco Loco', 'r6', 'Carlito', NULL, 120, 120, 'PE355.png'),
      (16, NULL, 'Hanky Panky', 'r6', 'Jenny Rom', NULL, 173, 173, 'PE330.png'),
      -- Retail owners of the R5 additions. The dates of the R5 charts
      -- below do not date these owners' first appearances.
      -- Blow My Mind's BPM and card come from its arcade .sm and BG.
      (17, NULL, 'Blow My Mind', 'Initial', 'Alphadelta', NULL, 131.13, 131.13, 'PE06.png'),
      (18, 42, 'Chicken Wing', 'Initial', NULL, NULL, 200, 200, NULL),
      (19, 39, 'Dance with me', 'Initial', NULL, NULL, 122, 122, NULL),
      (20, 19, 'Don''t Bother Me', 'Initial', NULL, NULL, 110, 110, NULL),
      (21, 29, 'Emperor', 'Initial', NULL, NULL, 150, 150, NULL),
      (22, 1212, 'Eres Para Mi', 'Initial', NULL, NULL, 128, 128, NULL),
      (23, 1251, 'Everybody', 'Initial', NULL, NULL, 110, 110, NULL),
      (24, 1253, 'Let the Sunshine In', 'Initial', NULL, NULL, 128, 128, NULL),
      (25, 31, 'Maria', 'Initial', NULL, NULL, 136, 136, NULL),
      (26, 1214, 'Mexi Mexi', 'Initial', NULL, NULL, 138, 138, NULL),
      (27, 1268, 'Monkey Magic', 'Initial', NULL, NULL, 151.9, 151.9, NULL),
      (28, 498, 'Oh! Rosa!', 'Initial', NULL, NULL, 148, 148, NULL),
      (29, 1261, 'Space Fantasy', 'Initial', NULL, NULL, 186, 186, NULL),
      (30, 45, 'Starian', 'Initial', NULL, NULL, 134.9, 134.9, NULL),
      -- Retail/July catalogue and note-grid matches: reports/pro-audit/remaining/next-batch.tsv
      (31, NULL, 'Incognito', 'Initial', 'Inspector K', NULL, 150, 150, 'PE25.png'),
      (32, NULL, 'July -Euromix-', 'Initial', 'JS14', NULL, 145, 145, 'PE29.png'),
      (33, NULL, 'All Of The World', 'r6', '-API-', NULL, 143, 143, 'PE302.png'),
      (34, NULL, 'Boom Digi Da', 'r6', 'Bambee', NULL, 139, 139, 'PE308.png'),
      (35, NULL, 'Breathing You In', 'r6', 'Zircon', 'Jillian Goldin', 136, 136, 'PE310.png'),
      (36, 27, 'Come to Me', 'Initial', NULL, NULL, 100, 107, NULL), -- BanYa, not Clon.
      (37, 23, 'Funky Tonight', 'Initial', NULL, NULL, 105, 105, NULL)
)
SELECT entry, coalesce(songId, (SELECT max(songId) FROM song)
                                  + count(*) FILTER (WHERE songId IS NULL) OVER (ORDER BY entry)) AS songId,
       songId IS NULL AS newSong, title, patch, artist, guest, bpmMin, bpmMax, cardFile,
       CASE WHEN entry IN (20,22,24,26,27,29,30) THEN 'r6' ELSE 'v1.03' END AS boundary
FROM catalog;

INSERT INTO song (songId, cutId, internalTitle)
SELECT x.songId, c.cutId, x.title FROM _pro_catalog_songs x
JOIN cut c ON c.internalTitle = 'Arcade' WHERE x.newSong;

WITH credits(title, entry) AS (
    SELECT artist, entry FROM _pro_catalog_songs WHERE artist IS NOT NULL
    UNION ALL SELECT guest, entry FROM _pro_catalog_songs WHERE guest IS NOT NULL
), names AS (
    SELECT title, CASE WHEN min(entry) <= 16 THEN 0 WHEN min(entry) <= 30 THEN 1 ELSE 2 END AS append
    FROM credits GROUP BY title
)
INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.append, x.title), x.title
FROM names x WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE a.internalTitle = x.title);

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT x.songId, a.artistId, 0, '' FROM _pro_catalog_songs x JOIN artist a ON a.internalTitle = x.artist
UNION ALL
SELECT x.songId, a.artistId, 1, 'feat. ' FROM _pro_catalog_songs x JOIN artist a ON a.internalTitle = x.guest;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId,
       CASE WHEN x.entry = 14 THEN 'Originally listed as Beat Bender.' END
FROM _pro_catalog_songs x JOIN _pro_versions v USING (patch)
JOIN operation o ON o.internalTitle = CASE WHEN x.newSong OR x.entry = 8 THEN 'INSERT' ELSE 'CROSS' END
UNION ALL
SELECT x.songId, v.versionId, o.operationId, NULL
FROM _pro_catalog_songs x JOIN _inf_versions v ON v.patch = x.boundary
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT EXISTS (SELECT 1 FROM songVersion e WHERE (e.songId,e.versionId)=(x.songId,v.versionId))
  AND NOT EXISTS (SELECT 1 FROM _inf_usb_songs u WHERE u.songId = x.songId)
UNION ALL
SELECT x.songId, v.versionId, o.operationId, NULL
FROM _pro_catalog_songs x JOIN _pro_versions v ON v.patch = x.boundary
JOIN operation o ON o.internalTitle = 'DELETE';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY x.songId),
       x.songId, l.languageId, x.title
FROM _pro_catalog_songs x JOIN language l ON l.internalTitle = 'English' WHERE x.newSong;
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM _pro_catalog_songs x JOIN _pro_versions v USING (patch) JOIN songTitle t USING (songId)
JOIN language l USING (languageId)
WHERE l.internalTitle <> 'English' OR t.title = x.title;

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY x.songId),
       x.songId, x.bpmMin, x.bpmMax
FROM _pro_catalog_songs x WHERE x.newSong;
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT min(b.songBpmId), x.songId, v.versionId
FROM _pro_catalog_songs x JOIN _pro_versions v USING (patch) JOIN songBpm b USING (songId)
WHERE (b.bpmMin,b.bpmMax) = (x.bpmMin,x.bpmMax)
GROUP BY x.songId, v.versionId;

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY x.songId),
       x.songId, c.categoryId
FROM _pro_catalog_songs x JOIN category c ON c.internalTitle = 'WORLD MUSIC'
WHERE x.newSong;
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT min(c.songCategoryId), x.songId, v.versionId
FROM _pro_catalog_songs x JOIN _pro_versions v USING (patch) JOIN songCategory c USING (songId)
GROUP BY x.songId, v.versionId;

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY x.songId),
       x.songId, '/img/card/' || x.cardFile, 0
FROM _pro_catalog_songs x WHERE x.cardFile IS NOT NULL;

INSERT INTO songCardVersion (songCardId, versionId, operationId)
SELECT c.songCardId, v.versionId, o.operationId
FROM _pro_catalog_songs x JOIN _pro_versions v USING (patch) JOIN songCard c USING (songId)
JOIN operation o ON o.internalTitle = CASE WHEN x.cardFile IS NULL THEN 'EXISTS' ELSE 'INSERT' END
WHERE c.path <> '/img/card/913-revive.png';

-- Enter the seven Encore rosters in slot order. The song carryover into
-- PRO 2 is documented; the retained levels are PRO baselines, not a claim
-- that each slot was independently measured in every sequel patch.
-- PRO 2 charts use the July catalogue, the patch log and the filmed levels.
-- https://www.youtube.com/playlist?list=PLhea5XyvfhC0Z526MmANfT1CTvY7_vGNB
-- https://web.archive.org/web/20110901022124id_/http://www.piupro.com/page/support/pro-2-arcade-software-updates/
CREATE TEMP TABLE _pro_catalog_charts AS
WITH encore(entry, levels) AS (
    VALUES (1, '[1,4,7,10,8,11,2]'), (2, '[1,3,7,10,7,13,3]'),
           (3, '[1,3,7,12,4,11,9]'), (4, '[1,4,7,10,4,11,8]'),
           (5, '[1,3,7,8,2,8,4]'), (6, '[1,4,9,11,7,12,4]'),
           (7, '[1,4,9,10,3,11,7]')
), roles(slotNo, mode, label) AS (
    VALUES (0,'S','EASY'), (1,'S','NORMAL'), (2,'S','HARD'), (3,'S','CRAZY'),
           (4,'D','FREESTYLE'), (5,'D','NIGHTMARE'), (6,'HDB','HALF-DOUBLE')
), slots(entry, slotNo, patch, mode, level, label, maker, chartId) AS (
    SELECT x.entry, n.slotNo, 'Encore', n.mode, j.value, n.label,
           CASE WHEN x.entry = 1 THEN CASE n.slotNo
               WHEN 0 THEN 'K. WARD' WHEN 5 THEN 'N. PSYHOGIOS' ELSE 'J. DREAD' END END,
           NULL
    FROM encore x CROSS JOIN json_each(x.levels) j JOIN roles n ON n.slotNo = j.key
    UNION ALL
    SELECT * FROM (VALUES
      -- Utopia's PRO Crazy differs from the later Fiesta 2 S17. Keep the
      -- other five observed retail levels in the report until matched.
      (8,3,'Initial','S',11,'CRAZY',NULL,NULL),
      -- Go's five main-series slots are paired by role; the PRO Easy and
      -- the G. Marchan Routine are distinct from them.
      (9,0,'Initial','S',1,'EASY',NULL,NULL),
      (9,1,'Initial','S',3,'NORMAL',NULL,2460),
      (9,2,'Initial','S',6,'HARD',NULL,2459),
      (9,3,'Initial','S',9,'CRAZY',NULL,2461),
      (9,4,'Initial','D',3,'FREESTYLE',NULL,2463),
      (9,5,'Initial','D',9,'NIGHTMARE',NULL,2462),
      (9,7,'r14','R',9,'TWO PLAYERS','G. MARCHAN',NULL),
      -- The r14 Half-Doubles are new slots, not the owners' debuts in PRO 2.
      (10,3,'r6','S',9,'CRAZY',NULL,NULL),
      (10,6,'r14','HDB',7,'HALF-DOUBLE','G. MARCHAN',NULL),
      (11,3,'r6','S',8,'CRAZY',NULL,NULL),
      (11,6,'r14','HDB',9,'HALF-DOUBLE','G. MARCHAN',NULL),
      (12,3,'r6','S',9,'CRAZY',NULL,NULL),
      (12,6,'r14','HDB',10,'HALF-DOUBLE','E. HOLNIKER',NULL),
      -- The r12 journal confirms the Hard chart already existed. Use
      -- the nearest known S7 in r6 without claiming to know its old meter.
      (13,2,'r6','S',7,'HARD','E. HOLNIKER',NULL),
      (13,3,'r6','S',10,'CRAZY','E. HOLNIKER',NULL),
      (14,0,'r6','S',1,'EASY','J. DREAD',NULL),
      (14,1,'r6','S',1,'NORMAL','J. DREAD',NULL),
      (15,0,'r6','S',1,'EASY','K. PROCTOR',NULL),
      (15,1,'r6','S',4,'NORMAL','K. PROCTOR',NULL),
      (15,2,'r6','S',8,'HARD',NULL,NULL),
      (15,3,'r6','S',9,'CRAZY',NULL,NULL),
      (15,4,'r6','D',2,'FREESTYLE',NULL,NULL),
      (15,5,'r6','D',10,'NIGHTMARE',NULL,NULL),
      (15,6,'r6','HDB',3,'HALF-DOUBLE',NULL,NULL),
      (16,0,'r6','S',1,'EASY',NULL,NULL),
      (16,1,'r6','S',4,'NORMAL',NULL,NULL),
      (16,2,'r6','S',7,'HARD',NULL,NULL),
      (16,3,'r6','S',9,'CRAZY',NULL,NULL),
      (16,4,'r6','D',8,'FREESTYLE','G. MARCHAN',NULL),
      (16,5,'r6','D',10,'NIGHTMARE','S. HANSON',NULL),
      -- Utopia's retail chart list and filmed PRO slots. Easy and Normal
      -- are covered by the later retail audit.
      -- https://youtu.be/Ap61INYJMTk https://youtu.be/4fJTAZvK1-Q
      -- https://youtu.be/pwRhIl62Xho https://youtu.be/vA71dlGfifY
      (8,2,'Initial','S',6,'HARD','K. WARD',NULL),
      (8,4,'Initial','D',6,'FREESTYLE','J. CASARINO',NULL),
      (8,5,'Initial','D',11,'NIGHTMARE','C. FOY',NULL),
      (8,6,'Encore','HDB',7,'HALF-DOUBLE','J. DREAD',NULL),
      -- R5's new slots are distinct from the retail baselines, supported
      -- by the dated list above and the recordings in reports/pro-audit/r5.tsv.
      -- Carry PRO 1/2 slots to the Infinity boundary (including Everybody
      -- by the filmed notes); the explicitly PRO-only slots stop at r6.
      -- Blow My Mind: the retail roster agrees with the arcade .sm file.
      (17,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/O9zBamDVI8I
      (17,1,'Initial','S',2,'NORMAL','K. WARD',NULL),
      (17,2,'Initial','S',5,'HARD','K. WARD',NULL), -- https://youtu.be/ETMMUb79l-g
      (17,3,'Initial','S',10,'CRAZY','C. FOY',NULL),
      (17,4,'R5','D',4,'FREESTYLE','J. DREAD',NULL), -- https://youtu.be/tsQ3DiOk7Pw
      (17,5,'Initial','D',10,'NIGHTMARE','C. FOY',NULL), -- https://youtu.be/-oQ-lh7mIA4
      (18,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/YEou9iFfcWs
      (18,4,'R5','D',6,'FREESTYLE','J. DREAD',NULL), -- https://youtu.be/zKxgSSK26ZI
      (19,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/lqoUyLy3-HQ
      (19,5,'R5','D',9,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/bAeYdb1jt4o
      (20,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/5P1UK8VmgBA
      (20,5,'R5','D',9,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/IKZYliOG7Lk
      (21,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/stT0gr4aMgg
      (21,5,'R5','D',9,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/5lw54nAzfww
      (22,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/QIbEkhVkUo8
      (22,5,'R5','D',12,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/eD9nCbk8u0o
      (23,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/sx8WqHie0_s
      (23,5,'R5','D',8,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/kHDByePHoy8
      (24,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/WrcZHIn23uM
      (24,5,'R5','D',8,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/OMBuy03Jy-A
      (25,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/3DsJgcVpp7g
      (25,5,'R5','D',8,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/e-Fed7lNcfw
      (26,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/uQPyxxpe6aU
      (26,5,'R5','D',11,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/E0Dw7unkW9E
      -- Monkey Magic D9 is in the retail list. The contemporary R5 list
      -- ties it to HDB9; the new Nightmare D10 is a different pattern.
      (27,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/zM9RJ7qyo7E
      (27,5,'Initial','D',9,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/wotYULdAe9k
      (27,7,'R5','D',10,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/jPqmFjnW378
      (28,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/OjrdpNtRD5A
      (28,5,'R5','D',9,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/Gn1PSf8RP94
      (29,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/JnBJONe36w8
      (29,5,'R5','D',10,'NIGHTMARE','J. DREAD',NULL), -- https://youtu.be/fr0hht_-8GA
      (30,0,'Initial','S',1,'EASY','K. WARD',NULL), -- https://youtu.be/SdN1xKo5QJo
      (30,5,'R5','D',10,'NIGHTMARE','J. DREAD',NULL) -- https://youtu.be/Sdm1801qaeg
    )
)
SELECT coalesce(s.chartId, (SELECT max(chartId) FROM chart) + count(*) FILTER (WHERE s.chartId IS NULL)
                            OVER (ORDER BY CASE WHEN s.entry <= 16 AND NOT (s.entry = 8 AND s.slotNo <> 3)
                                                THEN 0 ELSE 1 END, s.entry,s.slotNo)) AS chartId,
       s.chartId IS NULL AS newChart, s.entry, x.songId, s.slotNo, v.versionId,
       m.modeId, d.difficultyId, l.labelId, a.stepmakerId, x.boundary
FROM slots s JOIN _pro_catalog_songs x USING (entry) JOIN _pro_versions v ON v.patch = s.patch
JOIN mode m ON m.internalAbbreviation = s.mode JOIN difficulty d ON d.value = s.level
JOIN label l ON l.internalTitle = s.label LEFT JOIN stepmaker a ON a.internalTitle = s.maker
LEFT JOIN chart c ON c.chartId = s.chartId AND c.songId = x.songId
WHERE s.chartId IS NULL OR c.chartId IS NOT NULL;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _pro_catalog_charts WHERE newChart;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT chartId, stepmakerId, 0, '' FROM _pro_catalog_charts WHERE stepmakerId IS NOT NULL
UNION ALL
SELECT c.chartId, s.stepmakerId, 0, ''
FROM (VALUES (10771,'K. WARD'),(10718,'J. DREAD'),(10719,'K. WARD')) x
JOIN chart c ON c.chartId = x.column1 JOIN stepmaker s ON s.internalTitle = x.column2;

CREATE TEMP VIEW _pro_catalog_boundary AS
SELECT patch, versionId FROM _inf_versions WHERE patch = 'v1.03'
UNION ALL SELECT patch, versionId FROM _pro_versions WHERE patch = 'r6';

INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, x.versionId, o.operationId, NULL
FROM _pro_catalog_charts x JOIN operation o ON o.internalTitle = CASE WHEN x.newChart THEN 'INSERT' ELSE 'CROSS' END
UNION ALL
SELECT x.chartId, v.versionId, o.operationId, NULL
FROM _pro_catalog_charts x JOIN _pro_catalog_boundary v ON v.patch = x.boundary
JOIN operation o ON o.internalTitle = 'DELETE'
UNION ALL
SELECT x.chartId, v.versionId, o.operationId,
       CASE x.entry WHEN 8 THEN 'Fixed processing of very short holds in PRO R5.'
                    WHEN 27 THEN 'Moved from Nightmare D9 to Half-Double H9.'
                    ELSE 'Hard rerated to S7; pre-r12 level is not recorded.' END
FROM _pro_catalog_charts x JOIN _pro_versions v ON v.patch = CASE WHEN x.entry IN (8,27) THEN 'R5' ELSE 'r12' END
JOIN operation o ON o.internalTitle = 'UPDATE'
WHERE (x.entry,x.slotNo) IN ((8,3),(13,2),(27,5));
DROP VIEW _pro_catalog_boundary;

-- The r12 notes do not name which Poco Loco/Hanky Panky charts changed.
-- Record the documented updates at song level without inventing slot IDs.
WITH changes(entry, patch, description) AS (
    VALUES (10,'r14','Added a BGA in PRO 2 r14.'),
           (12,'r14','Added a BGA in PRO 2 r14.'),
           (14,'r12','Corrected the song credit to Piotr ''JazzCat'' Pacyna.'),
           (15,'r12','Updated charts and sync; the changelog does not identify the slots.'),
           (16,'r12','Updated charts and sync; the changelog does not identify the slots.')
)
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, x.description
FROM changes x JOIN _pro_catalog_songs s USING (entry) JOIN _pro_versions v ON v.patch = x.patch
JOIN operation o ON o.internalTitle = 'UPDATE';
-- Arcade note grids from the PRO 2 archive and the filmed slots listed in
-- reports/Сверка чартов PRO и PRO 2.md. Encore's five Miss S' Story grids
-- match the existing main-series IDs (including padding for the six-panel
-- chart); use the Encore levels without allocating duplicate physical IDs.
-- Undated PRO 2 observations are placed at the last modeled PRO 2 snapshot,
-- not asserted as new content of the r14 patch.
-- Dated Arcade observations of the same cut, mode and slot are treated as
-- the same chart when the ratings agree or are close and no replacement
-- is known. r6 and r12 are observation snapshots, not asserted debuts.
-- https://youtu.be/hxGEN4_VKT0 (early menu)
-- https://youtu.be/mlXWHM4HJ1A (autumn menu with r12 content)
-- Full per-chart evidence: reports/pro2-revisions-followup/per-id.tsv
-- https://archive.org/details/pump-it-up-pro-2-ac_202411
CREATE TEMP TABLE _pro_verified_slots AS
WITH slots(songId, chartId, patch, mode, level, slot, maker) AS (
    VALUES
      (435,2506,'Encore','S',4,'NORMAL',NULL),
      (435,2504,'Encore','S',6,'HARD',NULL),
      (435,3205,'Encore','S',9,'CRAZY',NULL),
      (435,2507,'Encore','D',6,'FREESTYLE',NULL),
      (435,3204,'Encore','HDB',7,'HALF-DOUBLE',NULL),
      (202,NULL,'r6','S',1,'EASY','S. HANSON'), -- https://youtu.be/lzWmduaIFMQ
      (202,NULL,'r6','S',3,'NORMAL','S. HANSON'), -- Observed before r12; not an exact revision: https://youtu.be/DCHOrmbbzGs?t=123
      (1370,NULL,'r6','S',3,'HARD','J. DREAD'),
      (1370,NULL,'r6','S',7,'CRAZY','J. DREAD'),
      (1370,NULL,'r12','HDB',8,'HALF-DOUBLE','N. PSYHOGIOS'),
      (1370,NULL,'r6','D',1,'FREESTYLE','E. HOLNIKER'),
      (1370,NULL,'r6','D',8,'NIGHTMARE','J. DREAD'),
      (1370,NULL,'r14','R',3,'TWO PLAYERS','M. CANNON'), -- https://youtu.be/YWPNe_vcRbE
      (1369,NULL,'r12','S',1,'EASY','J. DREAD'),
      (1369,NULL,'r12','S',2,'NORMAL','J. DREAD'),
      (1369,NULL,'r12','D',3,'FREESTYLE','E. HOLNIKER'),
      (1369,NULL,'r12','D',8,'NIGHTMARE','S. HANSON'),
      (1366,NULL,'r12','S',1,'EASY','E. HOLNIKER'),
      (1366,NULL,'r12','S',3,'NORMAL','E. HOLNIKER'),
      (1366,NULL,'r12','S',5,'HARD','E. HOLNIKER'),
      (1366,NULL,'r12','D',3,'FREESTYLE','E. HOLNIKER'),
      (1366,NULL,'r12','D',10,'NIGHTMARE','S. HANSON'),
      (1367,NULL,'r12','S',1,'EASY','G. MARCHAN'),
      (1367,NULL,'r12','S',2,'NORMAL','G. MARCHAN'),
      (1367,NULL,'r12','S',6,'HARD','G. MARCHAN'),
      (1367,NULL,'r12','D',3,'FREESTYLE','E. HOLNIKER'),
      (1367,NULL,'r12','D',11,'NIGHTMARE','J. DREAD'),
      (1367,NULL,'r6','R',9,'TWO PLAYERS','S. HANSON'), -- Early routine credited to Sean; meter inferred from the later recording: https://youtu.be/AhG7HNURaGs?t=105
      (201,NULL,'r6','S',1,'EASY','J. DREAD'), -- https://youtu.be/2aT2_512f1c
      (201,NULL,'r6','S',3,'NORMAL','J. DREAD'),
      (205,NULL,'r6','S',1,'EASY','W. SMITH'),
      (205,NULL,'r6','S',4,'NORMAL','W. SMITH'),
      (205,NULL,'r6','S',7,'HARD','W. SMITH'),
      (205,NULL,'r6','D',10,'FREESTYLE','K. PROCTOR'),
      -- April beta shows Routine gameplay; use the nearest readable meter.
      -- https://youtu.be/pfW9pvuwEmU?t=119 https://youtu.be/NxRYeebMBZQ?t=4
      (205,NULL,'r6','R',9,'TWO PLAYERS','M. CANNON'),
      (207,NULL,'r6','S',1,'EASY','W. SMITH'), -- https://youtu.be/V2TVr8BVZb4
      (204,NULL,'r12','S',1,'EASY','M. CANNON'), -- https://youtu.be/g3RkiUe-cNI
      (1368,NULL,'r6','S',1,'EASY','E. HOLNIKER'),
      (1368,NULL,'r6','S',4,'NORMAL','E. HOLNIKER'),
      -- Carry the beta Hard/Nightmare slots into r6. Keep the autumn
      -- meters here for stable ID allocation; stage beta meters below.
      -- https://youtu.be/hxGEN4_VKT0?t=132 https://youtu.be/mlXWHM4HJ1A?t=226
      (1368,NULL,'r6','S',5,'HARD','E. HOLNIKER'),
      (1368,NULL,'r6','D',5,'FREESTYLE','E. HOLNIKER'),
      (1368,NULL,'r6','D',10,'NIGHTMARE','D. RENZETTI'),
      (1368,NULL,'r14','R',8,'TWO PLAYERS','M. CANNON'), -- https://youtu.be/awuVMNZKR-k
      (1362,NULL,'r6','R',9,'TWO PLAYERS','G. MARCHAN') -- https://youtu.be/o1YVqdbhZas?t=112
), retail(songId, chartId, mode, level, slot) AS (
    -- The early grids match the established physical IDs. Keep other
    -- mixes' ratings and the separate Ignition Starts R5 charts.
    VALUES
      (15,101,'S',5,'HARD'), (15,102,'S',9,'CRAZY'), (15,103,'D',6,'FREESTYLE'),
      (27,186,'S',3,'NORMAL'), (27,180,'S',5,'HARD'), (27,187,'D',6,'FREESTYLE'),
      (23,149,'S',4,'HARD'), (23,152,'D',5,'FREESTYLE')
), recovered(entry, patch, mode, level, slot, maker) AS (
    VALUES
      (31,'Initial','S',1,'EASY','K. WARD'), (31,'Initial','S',3,'NORMAL','J. DREAD'),
      (31,'Initial','S',6,'HARD','J. DREAD'), (31,'Initial','S',9,'CRAZY','J. DREAD'),
      (31,'Initial','D',10,'NIGHTMARE','J. DREAD'),
      -- D6 in the retail catalog, D7 in the filmed PRO 2 roster. Keep
      -- the same Freestyle ID; its later level is staged below.
      (31,'Initial','D',6,'FREESTYLE','J. DREAD'), (31,'Encore','HDB',2,'HALF-DOUBLE','J. DREAD'),
      (31,'r14','S',8,'CRAZY','J. DREAD'),
      (32,'Initial','S',1,'EASY','K. WARD'), (32,'Initial','S',3,'NORMAL','K. WARD'),
      (32,'Initial','S',6,'HARD','K. WARD'), (32,'Initial','S',9,'CRAZY','K. WARD'),
      (32,'Initial','D',7,'FREESTYLE','J. DREAD'), (32,'Initial','D',9,'NIGHTMARE','J. DREAD'),
      (32,'Encore','HDB',4,'HALF-DOUBLE','J. DREAD'), (32,'r14','S',11,'CRAZY','J. DREAD'),
      -- Carry one ordinary Easy slot with each July owner as a baseline;
      -- the remaining roster is observed in PRO 2 without a dated debut.
      (33,'r6','S',1,'EASY','S. HANSON'), (33,'r14','S',3,'NORMAL','S. HANSON'),
      (33,'r14','S',5,'HARD','S. HANSON'), (33,'r14','S',9,'CRAZY','S. HANSON'),
      (33,'r14','D',3,'FREESTYLE','E. HOLNIKER'), (33,'r14','D',10,'NIGHTMARE','E. HOLNIKER'),
      (33,'r14','HDB',3,'HALF-DOUBLE','J. DREAD'),
      (34,'r6','S',1,'EASY','E. HOLNIKER'), (34,'r14','S',4,'NORMAL','E. HOLNIKER'),
      (34,'r14','S',6,'HARD','E. HOLNIKER'), (34,'r14','S',8,'CRAZY','E. HOLNIKER'),
      (34,'r14','D',4,'FREESTYLE','E. HOLNIKER'), (34,'r14','D',9,'NIGHTMARE','S. HANSON'),
      (35,'r6','S',1,'EASY','J. DREAD'), (35,'r14','S',2,'NORMAL','J. DREAD'),
      (35,'r14','S',6,'HARD','J. DREAD'), (35,'r14','S',10,'CRAZY','J. DREAD'),
      (35,'r14','D',7,'FREESTYLE','K. PROCTOR'), (35,'r14','D',9,'NIGHTMARE','E. HOLNIKER'),
      (35,'r14','HDB',10,'HALF-DOUBLE','E. HOLNIKER')
), evidence AS (
    SELECT *, 0 AS phase, 0 AS replaced FROM slots
    UNION ALL
    SELECT songId, chartId, 'Initial', mode, level, slot, NULL, 1, 0 FROM retail
    UNION ALL
    SELECT s.songId, NULL, x.patch, x.mode, x.level, x.slot, x.maker, 1,
           x.entry IN (31,32) AND x.slot = 'CRAZY' AND x.patch = 'Initial'
    FROM recovered x JOIN _pro_catalog_songs s USING (entry)
)
SELECT coalesce(x.chartId, (SELECT max(chartId) FROM chart)
            + count(*) FILTER (WHERE x.chartId IS NULL) OVER (ORDER BY x.phase, x.songId, x.mode, x.level, x.slot)) AS chartId,
       x.chartId IS NULL AS newChart, x.songId, v.versionId, m.modeId, d.difficultyId, l.labelId, s.stepmakerId,
       x.phase, x.replaced
FROM evidence x JOIN _pro_versions v USING (patch)
JOIN mode m ON m.internalAbbreviation = x.mode
JOIN difficulty d ON d.value = x.level JOIN label l ON l.internalTitle = x.slot
LEFT JOIN stepmaker s ON s.internalTitle = x.maker
LEFT JOIN chart c ON c.chartId = x.chartId AND c.songId = x.songId
WHERE x.chartId IS NULL OR c.chartId IS NOT NULL;
DROP TABLE _pro_catalog_songs;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _pro_verified_slots WHERE newChart;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT chartId, stepmakerId, 0, '' FROM _pro_verified_slots WHERE newChart AND stepmakerId IS NOT NULL;

INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, x.versionId, o.operationId, NULL
FROM _pro_verified_slots x
JOIN operation o ON o.internalTitle = CASE WHEN x.newChart THEN 'INSERT' ELSE 'CROSS' END
UNION ALL
-- Necromancy's observed Infinity availability window is not dated.
SELECT x.chartId, v.versionId, o.operationId, NULL
FROM _pro_verified_slots x
JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT x.replaced AND (x.newChart OR x.songId IN (23,27))
  AND NOT EXISTS (SELECT 1 FROM _inf_initial_chart_baseline b WHERE b.sourceKey = x.chartId)
UNION ALL
SELECT x.chartId, v.versionId, o.operationId, 'Replaced by a different Crazy pattern.'
FROM _pro_verified_slots x JOIN _pro_versions v ON v.patch = 'r14'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE x.replaced
UNION ALL
-- The two PRO-only Miss S' Story charts are separate from the five above.
-- https://youtu.be/_Ngq08GQuDI https://youtu.be/faBRhTb8fXI
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM chart c JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE c.songId = 435 AND c.chartId IN (10718,10719);

-- The audited retail and July crossovers. Each row uses role order
-- Easy / Normal / Hard / Crazy / Freestyle / Nightmare / Half-Double.
-- A slot is [level, existing chart ID] or [level, original stepmaker].
-- Sources and per-slot comparisons: reports/pro-audit/50-songs/slots.tsv
-- and reports/pro-audit/50-songs/disputed/slots.tsv.
CREATE TEMP TABLE _pro_audited_crossovers(songId INTEGER PRIMARY KEY, patch TEXT NOT NULL, slots TEXT NOT NULL);
INSERT INTO _pro_audited_crossovers VALUES
    (4, 'Initial', '[[1,"K. WARD"],[4,17],[6,18],[10,3154],[8,23]]'), -- Beethoven Virus
    (5, 'Initial', '[[1,"K. WARD"],[3,36],[6,29],[8,31],[7,34]]'), -- Solitary
    (8, 'Initial', '[[1,"K. WARD"],[2,"K. WARD"],[7,55],[8,56],[8,58],[11,59]]'), -- Final Audition 2
    (9, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[7,63],[9,65],[7,67]]'), -- Naissance
    (12, 'Initial', '[[1,"K. WARD"],[3,3132],[6,82],[11,85],[5,88],[11,87]]'), -- Final Audition
    (13, 'Initial', '[[1,"K. WARD"],[4,"K. WARD"],[8,91],[9,92]]'), -- Extravaganza
    (17, 'Initial', '[[1,"K. WARD"],[4,108],[6,109],[13,111],[6,113],[14,114]]'), -- Slam
    (26, 'Initial', '[[1,"K. WARD"],[5,175],[7,177],[11,178]]'), -- Beat of the War
    (28, 'Initial', '[[1,"K. WARD"],[3,3196],[6,191],[10,193],[8,188],[11,189]]'), -- Dr. M
    (30, 'Initial', '[[1,"K. WARD"],[3,3201],[6,208],[12,211],[6,204],[13,206]]'), -- Love is a Danger Zone
    (35, 'Initial', '[[1,"K. WARD"],[5,240],[8,241],[10,242],[9,236],[12,237]]'), -- Will o' the Wisp
    (40, 'Initial', '[[1,"K. WARD"],[4,3223],[7,274],[11,275],[11,279],[12,280]]'), -- Vook
    (43, 'Initial', '[[1,"K. WARD"],[4,"K. WARD"],[7,301],[11,303],[8,296]]'), -- Final Audition Episode 1
    (47, 'Initial', '[[1,"K. WARD"],[4,322],[9,324]]'), -- Beat of the War 2
    (48, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[8,333],[13,335],[9,328],[14,330]]'), -- Moonlight
    (49, 'Initial', '[[1,"K. WARD"],[5,"K. WARD"],[8,"K. WARD"],[11,339]]'), -- Witch Doctor
    (50, 'Initial', '[[1,"K. WARD"],[5,348],[9,350],null,[11,345],[15,346]]'), -- Love is a Danger Zone 2
    (51, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[8,354]]'), -- Phantom
    (52, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[6,364],[12,366],[7,361]]'), -- Papa Gonzales
    (53, 'Initial', '[null,null,[9,367],null,[10,369],[15,370]]'), -- Try to B.P.M - Love is a Danger Zone (Remix)
    (56, 'Initial', '[[1,"K. WARD"],[3,381],null,null,[7,386],[13,387]]'), -- Hi-Bi
    (57, 'Initial', '[[1,"K. WARD"],[3,394],[7,391],null,[7,395],[13,389],[12,"N. PSYHOGIOS"]]'), -- Solitary 2
    (58, 'Initial', '[[1,"K. WARD"],[3,3254],[5,3253],[13,401],[8,396],[14,397]]'), -- Canon-D
    (59, 'Initial', '[null,null,[9,403],null,null,[14,406]]'), -- Treme-Vook of the War (Remix)
    (63, 'Initial', '[[1,"K. WARD"],[3,424],[6,421],[10,423],[5,425],[11,417]]'), -- Final Audition 3 U.F
    (64, 'Initial', '[[1,"K. WARD"],[3,427],[6,430],[10,431],[6,426],[10,428]]'), -- Naissance 2
    (66, 'Initial', '[[1,"K. WARD"],[3,438],[6,439],[12,441],[6,6519],[13,442]]'), -- Blazing
    (67, 'Initial', '[[1,"K. WARD"],[4,3524],[8,445],[12,446],[9,447],[14,449]]'), -- Pump Me Amadeus
    (68, 'Initial', '[[1,"K. WARD"],[4,3533],[8,454],[11,455]]'), -- X-Treme
    (69, 'Initial', '[[1,"K. WARD"],[3,457],[7,458],[10,459],[8,460]]'), -- Get Up!
    (71, 'Initial', '[[1,"K. WARD"],[3,470],[5,471],[9,473],null,[10,469]]'), -- Hot
    (74, 'Initial', '[[1,"K. WARD"],null,null,[11,491],[7,486]]'), -- I'll Give You All My Love
    (100, 'Initial', '[[1,"K. WARD"],null,[6,650],null,[5,655]]'), -- Witch Doctor #1
    (101, 'Initial', '[[1,"K. WARD"],null,null,null,[5,656]]'), -- Arch of Darkness
    (102, 'r6', '[[1,"K. WARD"],[7,665],null,[15,669],null,null,[10,"J. DREAD"]]'), -- Chimera
    (103, 'Initial', '[[1,"K. WARD"],[3,675],[4,676],null,[5,673]]'), -- Do You Know That - Old School
    (104, 'Initial', '[[1,"K. WARD"],[3,678],[6,679],null,null,[15,684]]'), -- Gun Rock
    (105, 'Initial', '[[1,"K. WARD"],[4,689],[8,690],[11,691],[7,685]]'), -- Bullfighter's Song
    (107, 'Initial', '[[1,"K. WARD"],[2,700]]'), -- Final Audition Episode 2-1
    -- Crazy S15 is recorded in the original PRO by January 2009.
    -- Reconstruct the ordinary roster at the first modeled snapshot.
    -- https://youtu.be/Xh91KW-VnW4?t=120
    (108, 'Initial', '[null,[6,706]]'), -- Final Audition Episode 2-2
    (109, 'Initial', '[]'), -- Wi-Ex-Doc-Va (Remix); all four slots are in the refined evidence below.
    (110, 'Initial', '[null,null,[10,718],[15,719],null,[16,721]]'), -- Bemera (Remix)
    (126, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[6,"K. WARD"],[9,"K. WARD"],[5,"J. CASARINO"],[10,"J. CASARINO"]]'), -- Dance All Night
    (392, 'Initial', '[[1,"K. WARD"],[3,2293],null,null,[5,2296]]'), -- 2006 Love Song
    (396, 'Initial', '[[1,"K. WARD"],[3,"K. WARD"],[5,"K. WARD"],null,null,[10,"J. CASARINO"]]'), -- Chopstix
    (400, 'Initial', '[null,[2,2340],[5,3560],[10,2336],[5,2341],[10,2339]]'), -- Fly
    (404, 'Initial', '[[1,"K. WARD"],[2,"K. WARD"],[5,"K. WARD"],[7,"K. WARD"],[3,"J. CASARINO"],[8,"J. CASARINO"]]'), -- Groovin' Motion
    (424, 'Initial', '[[1,"K. WARD"],[3,2449],[6,2446],[11,2447],[6,2450],[13,2448],[11,"N. PSYHOGIOS"]]'), -- We Goin' Fly Remix
    (428, 'Initial', '[[1,"K. WARD"],[2,"K. WARD"]]'), -- My Friend
    (434, 'Initial', '[[1,"K. WARD"],[3,6448],[7,6449],null,null,[12,2502]]'); -- Hello

CREATE TEMP TABLE _pro_audited_slots AS
WITH roles(slotNo, mode, label) AS (
    VALUES (0,'S','EASY'), (1,'S','NORMAL'), (2,'S','HARD'), (3,'S','CRAZY'),
           (4,'D','FREESTYLE'), (5,'D','NIGHTMARE'), (6,'HDB','HALF-DOUBLE')
), refined(songId, slots) AS (
    -- [role index, level, identity]. Reuse the ID for a recognizable
    -- pattern with small note edits. For the 25 meter conflicts, use the
    -- retail number as a reconstruction, not a dated rerate. Fly Easy
    -- is a different grid from the S1 already represented by #2335.
    VALUES
        (4, '[[5,12,25]]'),
        (5, '[[5,11,35]]'),
        (9, '[[5,10,68]]'),
        (13, '[[4,8,95],[5,11,96]]'),
        (26, '[[4,8,172],[5,13,173]]'),
        (43, '[[5,13,297]]'),
        (47, '[[3,12,325],[4,8,326],[5,14,327]]'),
        (49, '[[5,15,343]]'),
        (50, '[[3,15,351]]'),
        (51, '[[3,13,356],[4,7,360],[5,13,358]]'),
        (52, '[[5,13,362]]'),
        (53, '[[3,15,368]]'),
        (56, '[[2,6,383],[3,11,384]]'),
        (57, '[[3,12,393]]'),
        (59, '[[3,14,404],[4,10,405]]'),
        (68, '[[4,7,3534],[5,13,451]]'),
        (69, '[[5,11,461]]'),
        (71, '[[4,5,468]]'),
        (74, '[[1,3,3518],[2,6,490],[5,11,487]]'),
        (100, '[[1,3,654],[3,11,651],[5,13,646]]'),
        (101, '[[1,3,659],[2,6,661],[3,9,662],[5,11,6514]]'), -- Crazy: same runs; localized hold edits.
        (102, '[[2,10,667],[4,12,3548],[5,16,671]]'),
        (103, '[[3,9,677],[5,11,674]]'),
        (104, '[[3,13,681],[4,5,682]]'),
        (105, '[[5,12,687]]'),
        (107, '[[2,7,702],[3,14,704],[4,9,697],[5,15,699]]'),
        (108, '[[2,10,707],[3,15,710],[4,11,3558],[5,16,713]]'), -- NX Crazy/Nightmare, not the Another slots.
        (109, '[[2,9,716],[3,15,717],[4,10,714],[5,16,715]]'),
        (110, '[[4,10,720]]'),
        (392, '[[2,5,2291],[3,9,2294],[5,10,2295]]'),
        (400, '[[0,1,"K. WARD"]]'),
        (428, '[[2,4,6500],[3,9,2472],[4,5,2475]]'), -- Crazy: same lanes and order after comparison with Zero.
        (434, '[[3,11,6450],[4,7,2501]]')
), snapshotSlots(songId, slotNo, level, identity, slotPatch, phase) AS (
    -- Prefer crossover IDs for the roster at the song's first appearance
    -- in the mix. A later chart needs its own evidence of a crossover.
    -- Model the retail Chopstix S9/D4 as the same PRO patterns later
    -- seen at S8/D5, distinct from the NX2 grids #2314/#2318.
    -- The exact patch of the meter changes is not known.
    -- Keep the separate #3557 identification as a modeling assumption.
    -- FAEP 2-2 H13 is also filmed in PRO, but HDB did not exist at Initial.
    -- Use Encore as the last PRO snapshot, not a dated H13 debut.
    -- https://youtu.be/Egj17b_WjSY?t=1 https://youtu.be/-7h4QxykO3A
    -- See reports/pro-audit/50-songs/final-seven/README.md.
    VALUES (108,0,1,3557,'Initial',3), (108,6,13,'N. PSYHOGIOS','Encore',0),
           (396,3,9,'K. WARD','Initial',5), (396,4,4,'J. CASARINO','Initial',5)
), evidence(songId, patch, slotNo, level, identity, phase, slotPatch) AS (
    SELECT x.songId, x.patch, j.key, j.value ->> 0, j.value ->> 1, 0, NULL
    FROM _pro_audited_crossovers x CROSS JOIN json_each(x.slots) j WHERE j.type = 'array'
    UNION ALL
    SELECT x.songId, x.patch, j.value ->> 0, j.value ->> 1, j.value ->> 2,
           CASE WHEN (j.value ->> 2) IN (662,710,713,2472) THEN 2 ELSE 1 END, NULL
    FROM _pro_audited_crossovers x JOIN refined r USING (songId) CROSS JOIN json_each(r.slots) j
    UNION ALL
    SELECT x.songId, x.patch, r.slotNo, r.level, r.identity, r.phase, r.slotPatch
    FROM _pro_audited_crossovers x JOIN snapshotSlots r USING (songId)
), slots AS (
    SELECT *, min(slotNo) FILTER (WHERE slotPatch IS NULL) OVER (PARTITION BY songId) AS firstSlot
    FROM evidence
)
SELECT coalesce(c.chartId, (SELECT max(chartId) FROM chart)
                 + count(*) FILTER (WHERE s.stepmakerId IS NOT NULL)
                       OVER (ORDER BY x.phase, x.songId, x.slotNo)) AS chartId,
       c.chartId IS NULL AS newChart, x.songId, v.versionId, m.modeId, d.difficultyId, l.labelId, s.stepmakerId, x.phase
FROM slots x JOIN roles n USING (slotNo)
-- For the three remaining July-only owners, carry one ordinary slot into the early
-- snapshot; the remaining observed slots have no dated build before r14.
-- Solitary 2 and We Goin' Fly Remix both have pre-R5 unlock codes.
-- The filmed PRO Easy belongs in the early baseline; Half-Double cannot
-- precede R5, so use Encore without claiming the exact revision.
-- http://www.piu-pro.com/2008/06/unlock-codes-take-me-back-and-other.html
-- http://www.piu-pro.com/2008/02/unlock-we-goin-fly.html
-- https://youtu.be/IVigPR2851A https://youtu.be/kQaEihvhpEc
-- https://youtu.be/Oe5aEJQJLVY https://youtu.be/CvCI8bH2orI
JOIN _pro_versions v ON v.patch = coalesce(x.slotPatch, CASE
    WHEN x.songId IN (57,424) AND x.slotNo = 6 THEN 'Encore'
    WHEN (x.patch = 'r6' OR x.songId IN (57,424)) AND x.slotNo <> x.firstSlot THEN 'r14'
    ELSE x.patch END)
JOIN mode m ON m.internalAbbreviation = n.mode JOIN label l ON l.internalTitle = n.label
JOIN difficulty d ON d.value = x.level
LEFT JOIN stepmaker s ON typeof(x.identity) = 'text' AND s.internalTitle = x.identity
LEFT JOIN chart c ON typeof(x.identity) = 'integer' AND c.chartId = x.identity AND c.songId = x.songId
WHERE c.chartId IS NOT NULL OR s.stepmakerId IS NOT NULL;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId,
       CASE x.songId
           WHEN 57 THEN 'Unlock condition: Enter 5, 7+9, 5, 7+9, 5, 7+9, 1+3 on the results screen.'
           WHEN 424 THEN 'Unlock condition: Enter 7, 7, 7+9, 7+3, 7+5, 7 on the results screen.'
       END
FROM _pro_audited_crossovers x JOIN _pro_versions v USING (patch)
-- The retail PRO catalog predates the first main-series entries for
-- Dance All Night, Chopstix and Groovin' Motion.
JOIN operation o ON o.internalTitle = CASE WHEN x.songId IN (126,396,404) THEN 'INSERT' ELSE 'CROSS' END
UNION ALL
-- Preserve the independent Infinity roster without assigning an arcade
-- removal date. Cuts already present at the boundary stay available.
SELECT x.songId, v.versionId, o.operationId, NULL
FROM _pro_audited_crossovers x JOIN _inf_versions v ON v.patch = 'v1.03'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT EXISTS (SELECT 1 FROM songVersion e WHERE (e.songId,e.versionId)=(x.songId,v.versionId))
  AND NOT EXISTS (
      SELECT 1 FROM _inf_song_catalog e
      WHERE (e.songId,e.patch)=(x.songId,v.patch) AND e.operationTitle IN ('INSERT','CROSS','EXISTS','REVIVE')
  );

-- Reuse one existing display value per field (per language for titles).
-- Prefer the latest earlier event; a later reference is a fallback, not
-- an asserted PRO localization, cover revision, category or tempo change.
CREATE TEMP VIEW _pro_audited_display AS
WITH refs(songId, field, variant, objectId, refId) AS (
    SELECT songId, 'title', languageId, songTitleId, versionId FROM songTitleVersion
    UNION ALL SELECT songId, 'bpm', 0, songBpmId, versionId FROM songBpmVersion
    UNION ALL SELECT songId, 'category', 0, songCategoryId, versionId FROM songCategoryVersion
    UNION ALL
    SELECT c.songId, 'card', 0, c.songCardId, e.versionId
    FROM songCardVersion e JOIN songCard c USING (songCardId) JOIN operation o USING (operationId)
    WHERE o.internalTitle <> 'DELETE'
), ranked AS (
    SELECT x.songId, r.field, r.variant, r.objectId, v.versionId,
           row_number() OVER (PARTITION BY x.songId,r.field,r.variant
             ORDER BY p.sortOrder >= v.sortOrder,
                      CASE WHEN p.sortOrder < v.sortOrder THEN -p.sortOrder ELSE p.sortOrder END,
                      r.objectId) AS priority
    FROM _pro_audited_crossovers x JOIN _pro_versions v USING (patch)
    JOIN refs r USING (songId) JOIN version p ON p.versionId = r.refId
)
SELECT songId, field, variant, objectId, versionId FROM ranked WHERE priority = 1;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT objectId, songId, variant, versionId FROM _pro_audited_display WHERE field = 'title';
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT objectId, songId, versionId FROM _pro_audited_display WHERE field = 'bpm';
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT objectId, songId, versionId FROM _pro_audited_display WHERE field = 'category';
INSERT INTO songCardVersion (songCardId, versionId, operationId)
SELECT x.objectId, x.versionId, o.operationId FROM _pro_audited_display x
JOIN operation o ON o.internalTitle = 'EXISTS' WHERE x.field = 'card';
DROP VIEW _pro_audited_display;
DROP TABLE _pro_audited_crossovers;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _pro_audited_slots WHERE newChart;
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT chartId, stepmakerId, 0, '' FROM _pro_audited_slots WHERE newChart;
INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, x.versionId, o.operationId, NULL FROM _pro_audited_slots x
JOIN operation o ON o.internalTitle = CASE WHEN x.newChart OR x.chartId = 3557 THEN 'INSERT' ELSE 'CROSS' END
UNION ALL
-- This boundary only blocks inheritance; it is not an arcade removal.
SELECT x.chartId, v.versionId, o.operationId, NULL
FROM _pro_audited_slots x JOIN _inf_versions v ON v.patch = 'v1.03'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT EXISTS (
    SELECT 1 FROM _chart_availability_input e WHERE (e.chartId,e.versionId)=(x.chartId,v.versionId)
);

CREATE TEMP VIEW _gap_versions AS
SELECT patch, versionId FROM _pro_versions UNION ALL SELECT patch, versionId FROM _inf_versions;

-- The July roster also includes GO! (EK Mix) and Switchback. Place their
-- ordinary matched slots at r6 like the other July rosters. Keep the
-- separate Half-Double and Routine at their previous placements, and keep
-- Switchback's r14 Crazy fix. https://youtu.be/s6Pf_U71M8g (Switchback beta)
CREATE TEMP TABLE _gap_move_pro2 AS
SELECT chartId FROM json_each('[3888,3889,3890,3891,3893,3894,4038,4039,4040,4042,4043]')
JOIN chart ON chartId=value;
UPDATE _chart_availability_input SET versionId=(SELECT versionId FROM _gap_versions WHERE patch='r6')
WHERE chartId IN (SELECT chartId FROM _gap_move_pro2)
  AND versionId=(SELECT versionId FROM _gap_versions WHERE patch='r14');
UPDATE _chart_rating_input SET versionId=(SELECT versionId FROM _gap_versions WHERE patch='r6')
WHERE chartId IN (SELECT chartId FROM _gap_move_pro2)
  AND versionId=(SELECT versionId FROM _gap_versions WHERE patch='r14');
UPDATE _chart_label_input SET versionId=(SELECT versionId FROM _gap_versions WHERE patch='r6')
WHERE chartLabelId IN (SELECT chartLabelId FROM chartLabel JOIN _gap_move_pro2 USING (chartId))
  AND versionId=(SELECT versionId FROM _gap_versions WHERE patch='r14');
DROP TABLE _gap_move_pro2;

CREATE TEMP TABLE _gap_entries AS
SELECT x.chartId, x.mode, x.level, x.slot, s.versionId, v.sortOrder
FROM _gap_slots x JOIN _gap_versions s USING (patch) JOIN version v USING (versionId);

-- Add owners documented in the PRO 2 roster but absent from this part
-- of the lineage. Reuse their existing display metadata, not new IDs.
CREATE TEMP TABLE _gap_owners AS
WITH placements(songId,patch) AS (
    VALUES (202,'r6'),(555,'r6'),(557,'r6'),(559,'r6'),(208,'r6'),(269,'r6'),
           (205,'r6'),(276,'r6'),(270,'r6'),(266,'r6'),(203,'r6'),
           (554,'r14'),(558,'r14')
)
SELECT x.songId, p.versionId, v.sortOrder
FROM placements x JOIN _gap_versions p USING (patch) JOIN version v USING (versionId);

INSERT INTO songVersion (songId, versionId, operationId)
SELECT x.songId, x.versionId, o.operationId FROM _gap_owners x
JOIN operation o ON o.internalTitle = CASE WHEN EXISTS (
    SELECT 1 FROM songVersion e JOIN version v USING (versionId) JOIN operation k USING (operationId)
    WHERE e.songId=x.songId AND v.sortOrder<x.sortOrder AND k.internalTitle<>'DELETE'
      AND NOT EXISTS (SELECT 1 FROM _derived_versionAncestor a
                      WHERE a.versionId=x.versionId AND a.ancestorId=e.versionId)
) THEN 'CROSS' ELSE 'INSERT' END;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT songTitleId, songId, languageId, versionId FROM (
    SELECT e.songTitleId, x.songId, e.languageId, x.versionId,
           row_number() OVER (PARTITION BY x.songId,e.languageId ORDER BY p.sortOrder) AS nearest
    FROM _gap_owners x JOIN songTitleVersion e USING (songId)
    JOIN _inf_versions i ON i.versionId=e.versionId JOIN version p ON p.versionId=i.versionId
) WHERE nearest=1;
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT songBpmId, songId, versionId FROM (
    SELECT e.songBpmId, x.songId, x.versionId,
           row_number() OVER (PARTITION BY x.songId ORDER BY p.sortOrder) AS nearest
    FROM _gap_owners x JOIN songBpmVersion e USING (songId)
    JOIN _inf_versions i ON i.versionId=e.versionId JOIN version p ON p.versionId=i.versionId
) WHERE nearest=1;
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT songCategoryId, songId, versionId FROM (
    SELECT e.songCategoryId, x.songId, x.versionId,
           row_number() OVER (PARTITION BY x.songId ORDER BY p.sortOrder) AS nearest
    FROM _gap_owners x JOIN songCategoryVersion e USING (songId)
    JOIN _inf_versions i ON i.versionId=e.versionId JOIN version p ON p.versionId=i.versionId
) WHERE nearest=1;
INSERT INTO songCardVersion (songCardId,versionId,operationId)
SELECT DISTINCT c.songCardId, x.versionId, o.operationId
FROM _gap_owners x JOIN songCard c USING (songId) JOIN operation o ON o.internalTitle='EXISTS'
WHERE EXISTS (
    SELECT 1 FROM songCardVersion e JOIN _inf_versions i USING (versionId) JOIN operation k USING (operationId)
    WHERE e.songCardId=c.songCardId AND k.internalTitle<>'DELETE'
);

INSERT INTO _chart_availability_input (chartId, versionId, operationId)
SELECT x.chartId, x.versionId, o.operationId FROM _gap_entries x
JOIN operation o ON o.internalTitle = CASE WHEN EXISTS (
    SELECT 1 FROM _chart_availability_input e JOIN version v USING (versionId) JOIN operation k USING (operationId)
    WHERE e.chartId=x.chartId AND v.sortOrder<x.sortOrder AND k.internalTitle<>'DELETE'
      AND NOT EXISTS (SELECT 1 FROM _derived_versionAncestor a
                      WHERE a.versionId=x.versionId AND a.ancestorId=e.versionId)
) THEN 'CROSS' ELSE 'INSERT' END;

-- Remove later appearances made redundant by the new predecessor, but
-- never turn a documented return into mere inheritance after a DELETE.
CREATE TEMP VIEW _gap_redundant_charts AS
SELECT e.chartId, e.versionId, e.internalDescription FROM _gap_entries x
JOIN _chart_availability_input e USING (chartId) JOIN operation o USING (operationId)
JOIN _derived_versionAncestor a ON a.versionId=e.versionId AND a.ancestorId=x.versionId
WHERE e.versionId<>x.versionId AND o.internalTitle IN ('INSERT','CROSS','EXISTS')
  AND NOT EXISTS (
      SELECT 1 FROM _chart_availability_input z JOIN operation k USING (operationId)
      JOIN _derived_versionAncestor b ON b.versionId=e.versionId AND b.ancestorId=z.versionId
      JOIN _derived_versionAncestor c ON c.versionId=z.versionId AND c.ancestorId=x.versionId
      WHERE z.chartId=e.chartId AND k.internalTitle='DELETE'
  );
DELETE FROM _chart_availability_input WHERE (chartId,versionId) IN (
    SELECT chartId,versionId FROM _gap_redundant_charts WHERE internalDescription IS NULL
);
UPDATE _chart_availability_input SET operationId=(SELECT operationId FROM operation WHERE internalTitle='EXISTS')
WHERE (chartId,versionId) IN (SELECT chartId,versionId FROM _gap_redundant_charts);

CREATE TEMP VIEW _gap_redundant_songs AS
SELECT e.songId, e.versionId, e.internalDescription FROM _gap_owners x
JOIN songVersion e USING (songId) JOIN operation o USING (operationId)
JOIN _derived_versionAncestor a ON a.versionId=e.versionId AND a.ancestorId=x.versionId
WHERE e.versionId<>x.versionId AND o.internalTitle IN ('INSERT','CROSS','EXISTS')
  AND NOT EXISTS (
      SELECT 1 FROM songVersion z JOIN operation k USING (operationId)
      JOIN _derived_versionAncestor b ON b.versionId=e.versionId AND b.ancestorId=z.versionId
      JOIN _derived_versionAncestor c ON c.versionId=z.versionId AND c.ancestorId=x.versionId
      WHERE z.songId=e.songId AND k.internalTitle='DELETE'
  );
DELETE FROM songVersion WHERE (songId,versionId) IN (
    SELECT songId,versionId FROM _gap_redundant_songs WHERE internalDescription IS NULL
);
UPDATE songVersion SET operationId=(SELECT operationId FROM operation WHERE internalTitle='EXISTS')
WHERE (songId,versionId) IN (SELECT songId,versionId FROM _gap_redundant_songs);

CREATE TEMP VIEW _gap_meter AS
SELECT x.chartId, x.versionId, m.modeId, d.difficultyId
FROM _gap_entries x JOIN mode m ON m.internalAbbreviation=x.mode
JOIN difficulty d ON d.value=x.level
WHERE x.chartId <> 3835;

-- Keep the old S5 dictionary ID for Coalesce without publishing it as
-- a patch rating. Allocate the recorded S6 with the other new ratings.
WITH candidates(chartId,modeId,difficultyId) AS (
    SELECT chartId,modeId,difficultyId FROM _gap_meter
    UNION ALL
    SELECT 3835,m.modeId,d.difficultyId
    FROM mode m JOIN difficulty d ON d.value=5 WHERE m.internalAbbreviation='S'
)
INSERT INTO chartRating (chartRatingId,chartId,modeId,difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId,x.modeId,x.difficultyId),
       x.chartId, x.modeId, x.difficultyId
FROM candidates x
WHERE NOT EXISTS (SELECT 1 FROM chartRating r
                  WHERE (r.chartId,r.modeId,r.difficultyId)=(x.chartId,x.modeId,x.difficultyId));
INSERT INTO _chart_rating_input (chartRatingId,chartId,versionId)
SELECT r.chartRatingId,x.chartId,x.versionId FROM _gap_meter x
JOIN chartRating r USING (chartId,modeId,difficultyId);

CREATE TEMP VIEW _gap_labels AS
SELECT x.chartId, x.versionId, l.labelId FROM _gap_entries x
JOIN label l ON l.internalTitle=x.slot;
INSERT INTO chartLabel (chartLabelId,chartId,labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base)
       + row_number() OVER (ORDER BY x.chartId,x.labelId), x.chartId,x.labelId
FROM _gap_labels x WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel e WHERE (e.chartId,e.labelId)=(x.chartId,x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId,versionId,operationId)
SELECT e.chartLabelId,x.versionId,o.operationId FROM _gap_labels x JOIN chartLabel e USING (chartId,labelId)
JOIN operation o ON o.internalTitle='INSERT';

DROP VIEW _gap_labels;
DROP VIEW _gap_meter;
DROP VIEW _gap_redundant_songs;
DROP VIEW _gap_redundant_charts;
DROP TABLE _gap_owners;
DROP TABLE _gap_entries;
DROP VIEW _gap_versions;

-- The retail chart list and arcade recordings name these slots in PRO
-- and PRO 2. The site either omits the slot or first records its badge
-- in Infinity. Attach it to the modeled PRO slot, not to the later rerate.
-- Oasis: https://web.archive.org/web/20071016043837id_/http://media.rhythmatic.net:80/archive/Pump%20Pro/prosonglist-final.htm
-- VVV: https://youtu.be/baIX8V9tEKY https://youtu.be/JZvCefPeSq0
-- Shooting Star: https://youtu.be/UhtecmLuFRI https://youtu.be/wMcjWxShi3Q
-- https://youtu.be/4WKO0XZZOSI https://youtu.be/6Bm-nySIlpw https://youtu.be/PtmPjn7wWro
-- PRO 2: paired arcade recordings (https://www.youtube.com/@vkimroyal),
-- including the ordinary revival slots assigned to the earlier July baseline.
-- EternuS Normal and Hell Flame Hard are named in the r12 changelog;
-- Switchback Crazy is also shown in the beta: https://youtu.be/s6Pf_U71M8g.
-- Man vs. Mountain Crazy is shown on the cabinet: https://youtu.be/vICuNXVEDYw.
-- https://web.archive.org/web/20110901022124id_/http://www.piupro.com/page/support/pro-2-arcade-software-updates/
-- That changelog lists Another Truth under New Routines. Its PRO 2
-- Routine uses the two-player format, unlike the later Infinity R13.
CREATE TEMP VIEW _pro_slot_label_corrections AS
WITH slots(sourceVersion, slot, chartIds) AS (
    VALUES
      (177, 'CRAZY', '[3769,10697]'),
      (177, 'EASY', '[10694]'),
      (177, 'FREESTYLE', '[10698]'),
      (177, 'HARD', '[10696]'),
      (177, 'NIGHTMARE', '[3771,10699]'),
      (177, 'NORMAL', '[10695]'),
      (179, 'CRAZY', '[3737]'),
      (179, 'EASY', '[3734]'),
      (179, 'FREESTYLE', '[3738]'),
      (179, 'HALF-DOUBLE', '[3740]'),
      (179, 'HARD', '[3736]'),
      (179, 'NIGHTMARE', '[3739]'),
      (179, 'NORMAL', '[3735]'),
      (180, 'CRAZY', '[10704]'),
      (180, 'EASY', '[10701]'),
      (180, 'FREESTYLE', '[10705]'),
      (180, 'HARD', '[3913,10703]'),
      (180, 'NIGHTMARE', '[10706]'),
      (180, 'NORMAL', '[3875,10702]'),
      (180, 'CRAZY', '[4041]'),
      (181, 'HALF-DOUBLE', '[3880]'),
      (182, 'ANOTHER', '[3824]'), -- Boulafacet Another Freestyle: https://youtu.be/qdnbsaeSJXk
      (182, 'CRAZY', '[3805,3870,3921,3928,3943,3950,3959,4008,4035,4070]'),
      (182, 'EASY', '[3802,3867,3918,3925,3940,3947,3956,4005,4032,4067]'),
      (182, 'FREESTYLE', '[3806,3871,3923,3929,3944,3951,3960,4009,4036,4071]'),
      (182, 'HALF-DOUBLE', '[3808,3873,3922,4051,4058]'),
      (182, 'HARD', '[3804,3869,3920,3927,3942,3949,3958,4007,4034,4069]'),
      (182, 'NIGHTMARE', '[3807,3872,3924,3930,3945,3952,3961,4010,4037,4072]'),
      (182, 'NORMAL', '[3803,3868,3919,3926,3941,3948,3957,4006,4033,4068]'),
      (182, 'TWO PLAYERS', '[10700]')
)
SELECT c.chartId, v.versionId, l.labelId, x.slot = 'TWO PLAYERS' AS allocationOrder
FROM slots x
CROSS JOIN json_each(x.chartIds) j JOIN chart c ON c.chartId = j.value
LEFT JOIN _pro2_july_charts s USING (chartId)
JOIN _pro_versions v ON v.sourceVersion = CASE WHEN s.chartId IS NOT NULL THEN 180 ELSE x.sourceVersion END
JOIN label l ON l.internalTitle = x.slot;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base)
       + row_number() OVER (ORDER BY x.allocationOrder, x.chartId, x.labelId), x.chartId, x.labelId
FROM _pro_slot_label_corrections x
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel l WHERE (l.chartId, l.labelId) = (x.chartId, x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _pro_slot_label_corrections x JOIN chartLabel l USING (chartId, labelId)
JOIN operation o ON o.internalTitle = 'INSERT';
DROP VIEW _pro_slot_label_corrections;

-- Carry the player count with the same chart across rerates and returns.
-- These PRO 2 Routines have either a later two-player label on the same
-- ID, or matching two-player PRO 2 footage (Coming Out, Xuxa, Deadbeat).
-- https://youtu.be/5aOrTbYFPMI https://youtu.be/UNwcCnee2S4
-- https://youtu.be/Of1zqSdcZAE
-- The four Infinity crossovers below retain the player counts documented
-- on their exact chart pages in NX/NX Absolute, not a default for mode R.
-- https://pumpout.anyhowstep.com/charts/373 https://pumpout.anyhowstep.com/charts/590
-- https://pumpout.anyhowstep.com/charts/3550 https://pumpout.anyhowstep.com/charts/3572
-- Infinity footage shows both player streams on #3519 (Another R17)
-- and #3970 (Rainspark, credited to K. Proctor and ZELLLOOO).
-- https://youtu.be/x36BPR-3FoI?t=24 https://youtu.be/SkFCYMBLmxQ?t=24
-- Rainspark's footage says R16; it confirms the player count, not a
-- patch-specific rerate from the archived R15.
CREATE TEMP VIEW _routine_player_labels AS
WITH counts(patch, tag, chartIds, allocationOrder) AS (
    VALUES
        ('r6', 'TWO PLAYERS', '[3622,3693,3724]', 0),
        ('r12', 'TWO PLAYERS', '[3702]', 0),
        ('r14', 'TWO PLAYERS', '[3636,3780,3809,3917,3946,4074,10708]', 0),
        ('v1.09', 'TWO PLAYERS', '[373,590]', 0),
        ('v1.09', 'THREE PLAYERS', '[3550,3572]', 0),
        ('v1.09', 'TWO PLAYERS', '[3519,3970]', 1)
), patches AS (
    SELECT patch, versionId FROM _pro_versions UNION ALL SELECT patch, versionId FROM _inf_versions
)
SELECT c.chartId, v.versionId, l.labelId, x.allocationOrder
FROM counts x JOIN patches v USING (patch)
CROSS JOIN json_each(x.chartIds) j JOIN chart c ON c.chartId = j.value
JOIN label l ON l.internalTitle = x.tag;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base)
       + row_number() OVER (ORDER BY x.allocationOrder, x.chartId, x.labelId), x.chartId, x.labelId
FROM _routine_player_labels x
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel l WHERE (l.chartId, l.labelId) = (x.chartId, x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _routine_player_labels x JOIN chartLabel l USING (chartId, labelId)
JOIN operation o ON o.internalTitle = 'INSERT';
DROP VIEW _routine_player_labels;

-- Allocate rating/label IDs after the earlier allocations so existing
-- IDs stay stable. Patch dates come from the catalog declarations above.
CREATE TEMP VIEW _recorded_slot_metadata AS
WITH filmed(chartId, patch, mode, level) AS (
    -- Filmed PRO/PRO 2 levels; the recordings do not name the revision.
    -- https://youtu.be/93VUD_B0YDk https://youtu.be/axOb9_wbE9I https://youtu.be/crHFDYaSi0E
    VALUES (3773, 'Encore', 'HDB', 13), (3779, 'r14', 'D', 11), (3612, 'r14', 'D', 12)
    UNION ALL
    SELECT chartId, patch, mode, level FROM _gap_slots WHERE chartId = 3835
)
SELECT chartId, versionId, modeId, difficultyId, labelId,
       CASE WHEN chartId IN (3749,3752,5020,5023) THEN 2 ELSE 0 END AS allocationOrder
FROM _pro_recorded_slots
UNION ALL
SELECT chartId, versionId, modeId, difficultyId, labelId, 1
FROM _inf_v110_cabinet_slots
UNION ALL
SELECT x.chartId, v.versionId, m.modeId, d.difficultyId, NULL, 2
FROM filmed x JOIN _pro_versions v USING (patch)
JOIN mode m ON m.internalAbbreviation = x.mode JOIN difficulty d ON d.value = x.level
UNION ALL
SELECT chartId, versionId, modeId, difficultyId, labelId,
       CASE WHEN chartId <= 10796 THEN 3 ELSE 4 END
FROM _pro_catalog_charts
UNION ALL
SELECT x.chartId, v.versionId, m.modeId, x.difficultyId, l.labelId, 4
FROM _pro_catalog_charts x JOIN _pro_versions v ON v.patch = 'R5'
JOIN mode m ON m.internalAbbreviation = 'HDB' JOIN label l ON l.internalTitle = 'HALF-DOUBLE'
WHERE x.entry = 27 AND x.slotNo = 5
UNION ALL
SELECT chartId, versionId, modeId, difficultyId, labelId, 5 + phase FROM _pro_verified_slots
UNION ALL
-- Preserve the allocated D7 rating ID; r14 is a later observation
-- snapshot, not an asserted revision of the Incognito Freestyle rerate.
SELECT x.chartId, v.versionId, x.modeId, d.difficultyId, NULL, 5 + x.phase
FROM _pro_verified_slots x JOIN _pro_versions v ON v.patch = 'r14'
JOIN difficulty d ON d.value = 7
WHERE x.chartId = 10873
UNION ALL
SELECT chartId, versionId, modeId, difficultyId, labelId, 7 + phase FROM _pro_audited_slots
UNION ALL
-- Keep the existing S8/D5 rating IDs in the final modeled PRO snapshot.
-- https://youtu.be/cQo4u-_mO7Q?t=3 https://youtu.be/aB_ENb20sXo?t=4
SELECT c.chartId, v.versionId, c.modeId, d.difficultyId, NULL, 11
FROM (VALUES (10981,8), (10982,5)) AS observed
JOIN _pro_audited_slots c ON c.chartId = observed.column1 AND c.songId = 396
JOIN _pro_versions v ON v.patch = 'Encore'
JOIN difficulty d ON d.value = observed.column2;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (
           ORDER BY CASE WHEN x.chartId = 10873 AND x.labelId IS NOT NULL THEN 13 ELSE x.allocationOrder END,
                    x.chartId), x.chartId, x.modeId, x.difficultyId
FROM _recorded_slot_metadata x WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE (r.chartId,r.modeId,r.difficultyId)=(x.chartId,x.modeId,x.difficultyId)
);
INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, x.chartId,
       CASE WHEN x.chartId IN (10858,10862)
            THEN (SELECT versionId FROM _pro_versions WHERE patch = 'r12')
            ELSE x.versionId END
FROM _recorded_slot_metadata x JOIN chartRating r USING (chartId,modeId,difficultyId);

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT lastId FROM _chart_label_allocation_base)
       + row_number() OVER (ORDER BY x.allocationOrder, x.chartId), x.chartId, x.labelId
FROM _recorded_slot_metadata x WHERE x.labelId IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM chartLabel l WHERE (l.chartId,l.labelId)=(x.chartId,x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _recorded_slot_metadata x JOIN chartLabel l USING (chartId,labelId)
JOIN operation o ON o.internalTitle = 'INSERT';
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, v.versionId, o.operationId
FROM _pro_catalog_charts x JOIN chartLabel l USING (chartId,labelId)
JOIN _pro_versions v ON v.patch = 'R5' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE x.entry = 27 AND x.slotNo = 5;
-- These retail roles are not present in the independently recorded
-- v1.10 catalog when Ignition Starts returns at different ratings.
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, v.versionId, o.operationId
FROM _pro_verified_slots x JOIN chartLabel l USING (chartId,labelId)
JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE x.songId = 15;
-- The roles above describe a PRO slot. In Infinity keep the independently
-- observed roles even where a reused pattern changes role or has no badge.
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, v.versionId, o.operationId
FROM _pro_audited_slots x JOIN chartLabel l USING (chartId,labelId)
JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT x.newChart AND NOT EXISTS (
    SELECT 1 FROM _chart_label_input e WHERE (e.chartLabelId,e.versionId)=(l.chartLabelId,v.versionId)
) AND EXISTS (
    SELECT 1 FROM _chart_availability_input e JOIN _inf_versions i USING (versionId)
    JOIN operation k USING (operationId)
    WHERE e.chartId = x.chartId AND k.internalTitle NOT IN ('DELETE','UPDATE')
);
DROP VIEW _recorded_slot_metadata;
DROP TABLE _pro_audited_slots;
DROP TABLE _pro_verified_slots;
DROP TABLE _pro_catalog_charts;
DROP TABLE _gap_slots;
DROP TABLE _inf_v110_cabinet_slots;
DROP TABLE _pro_recorded_slots;

-- Remaining retail PRO and July PRO 2 Arcade roster. Evidence and unresolved
-- matches are recorded in reports/pro-audit/catalog-completion/.
-- Roster dates are modeled snapshots, not independently dated chart debuts.
CREATE TEMP TABLE _pro_finish_new_rosters (
    code TEXT PRIMARY KEY, title TEXT, artist TEXT, guest TEXT,
    bpmMin REAL, bpmMax REAL, patch TEXT, slots TEXT
);
-- Slots: [role index, level, credit, later PRO level?, patch?, boundary?].
INSERT INTO _pro_finish_new_rosters VALUES
    ('PE02','Aliens in Our Midst','Corporation',NULL,116,116,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD",2],[2,5,"K. WARD"],[3,8,"C. FOY"],[4,3,"J. CASARINO"],[5,10,"C. FOY",9],[6,3,"J. DREAD"]]'),
    ('PE04','Art City','Virgill',NULL,122.142,122.142,'Initial','[[0,1,"K. WARD"],[1,2,"J. DREAD & K. WARD"],[2,5,"J. DREAD"],[3,8,"J. DREAD"],[4,6,"J. DREAD",5],[5,9,"J. DREAD"],[6,4,"J. DREAD"]]'),
    ('PE05','Be My Friend','Lagoona',NULL,79,158,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,9,"J. DREAD & K. WARD"],[4,4,"J. DREAD"],[5,9,"J. DREAD"],[6,2,"J. DREAD & E. STERLING"]]'),
    ('PE07','Boogie Land','Le Bruj',NULL,129,129,'Initial','[[0,1,"K. WARD"],[1,3,"J. DREAD",2],[2,5,"J. DREAD"],[3,8,"J. DREAD"],[4,4,"J. DREAD",5],[5,9,"J. DREAD"],[6,7,"J. DREAD"]]'),
    ('PE14','Destiny','Smiley',NULL,175,175,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,6,"K. WARD"],[3,11,"C. FOY & K. WARD & J. CASARINO",null,"Initial","r6"],[3,12,"J. DREAD",null,"r6"],[4,7,"J. CASARINO",8],[5,12,"C. FOY"],[6,12,"N. PSYHOGIOS"]]'),
    ('PE15','DJ Superstar','Oscillator X',NULL,140.513,140.513,'Initial','[[0,1,"K. WARD"],[1,3,"J. DREAD"],[2,6,"J. DREAD"],[3,7,"J. DREAD"],[4,5,"J. DREAD"],[5,8,"J. DREAD"],[6,2,"J. DREAD"],[7,10,"NOT G. MARCHAN",null,"r14"]]'),
    ('PE16','Do What You Wanna Do','Playmaker',NULL,128.944,128.944,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,10,"J. CASARINO"],[4,3,"J. CASARINO"],[5,10,"J. CASARINO"],[6,9,"J. DREAD"]]'),
    ('PE19','Exotica','Banzai',NULL,118,118,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,10,"K. WARD"],[4,5,"J. CASARINO",4],[5,13,"J. CASARINO",12],[6,7,"J. DREAD"]]'),
    ('PE21','Funk Factory','Money Deluxe',NULL,130,130,'Initial','[[0,1,"K. WARD"],[1,2,"K. WARD"],[2,5,"K. WARD"],[3,8,"C. FOY"],[4,5,"J. CASARINO",6],[5,8,"C. FOY"],[6,6,"J. DREAD"]]'),
    ('PE28','It''s Over Now','Virgill',NULL,125,125,'Initial','[[0,1,"K. WARD"],[1,3,"J. DREAD"],[2,7,"J. DREAD"],[3,8,"J. DREAD"],[4,6,"J. DREAD"],[5,10,"J. DREAD"],[6,6,"J. DREAD"]]'),
    ('PE32','Moonstone','Virgill',NULL,106,106,'Initial','[[0,1,"K. WARD"],[1,3,"J. DREAD"],[2,6,"J. DREAD"],[3,8,"J. DREAD"],[4,6,"J. DREAD"],[5,9,"J. DREAD"],[6,5,"J. DREAD"]]'),
    ('PE33','Nightmoves','Playmaker',NULL,130,130,'Initial','[[0,1,"K. WARD"],[1,2,"K. WARD"],[2,5,"K. WARD"],[3,9,"K. WARD"],[4,4,"J. DREAD",5],[5,12,"J. DREAD"],[6,4,"J. DREAD"]]'),
    ('PE35','Radius','KURi-ZiLL',NULL,152,152,'Initial','[[0,1,"K. WARD"],[1,5,"J. CASARINO"],[2,8,"J. CASARINO"],[3,11,"J. CASARINO"],[4,8,"J. CASARINO"],[5,12,"J. CASARINO"],[6,6,"N. PSYHOGIOS"]]'),
    ('PE36','Ra','Banzai',NULL,125,125,'Initial','[[0,1,"K. WARD"],[1,2,"K. WARD"],[2,5,"K. WARD"],[3,10,"K. WARD & C. FOY"],[4,3,"J. CASARINO"],[5,11,"J. CASARINO"],[6,4,"J. DREAD"]]'),
    ('PE38','Riders, Unite!','Andreas Viklund',NULL,136,136,'Initial','[[0,1,"K. WARD"],[1,4,"J. CASARINO"],[2,7,"J. CASARINO"],[3,12,"J. CASARINO"],[4,7,"J. CASARINO"],[5,12,"J. CASARINO"],[6,5,null]]'),
    ('PE39','Robotix','Kbit',NULL,150,150,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,9,"K. WARD & C. FOY"],[4,6,"K. WARD & J. DREAD"],[5,12,"J. DREAD"],[6,5,"J. DREAD"]]'),
    ('PE40','Round and Round','Eskimo & Icebird',NULL,128,128,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,6,"K. WARD"],[3,9,"J. CASARINO"],[4,3,"J. CASARINO"],[5,10,null],[6,2,"J. DREAD"]]'),
    ('PE43','Sunshine','Playmaker',NULL,124.6,124.6,'Initial','[[0,1,"K. WARD"],[1,2,"K. WARD"],[2,5,"K. WARD"],[3,11,"J. CASARINO"],[4,3,"J. CASARINO",2],[5,10,"J. CASARINO"],[6,4,"J. DREAD"]]'),
    ('PE45','Take My Time','Alphadelta',NULL,130.712,130.712,'Initial','[[0,1,"K. WARD"],[1,2,"J. CASARINO"],[2,5,"J. CASARINO"],[3,9,"J. CASARINO"],[4,4,"J. CASARINO",5],[5,9,"J. CASARINO"],[6,4,"J. DREAD"]]'),
    ('PE49','Who','KaW',NULL,141.78,141.78,'Initial','[[0,1,"K. WARD"],[1,2,"K. WARD"],[2,6,"J. DREAD"],[3,9,"J. DREAD"],[4,6,"J. DREAD"],[5,10,"J. DREAD",null,"Initial","r6"],[5,11,"J. DREAD",null,"r6"],[6,5,"J. DREAD"]]'),
    ('PE52','Zodiac','Banzai',NULL,107,107,'Initial','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,9,"K. WARD"],[4,2,"J. DREAD",4],[5,9,"J. DREAD"],[6,11,"J. DREAD"]]'),
    ('PE26','Infection','Inspector K',NULL,170,170,'r6','[[0,1,"K. WARD"],[1,3,"J. DREAD"],[2,8,"J. DREAD & K. WARD"],[3,10,"J. DREAD"],[4,4,"J. DREAD"],[5,10,"J. DREAD"],[6,9,"WINDEU"]]'),
    ('PE321','Disco Punks on Jolt','Blue Stahli',NULL,134,134,'r6','[[0,1,"E. HOLNIKER"],[1,3,"E. HOLNIKER"],[2,5,"E. HOLNIKER"],[3,9,"E. HOLNIKER"],[4,2,"E. HOLNIKER"],[5,11,"E. HOLNIKER"],[6,9,"E. HOLNIKER"],[7,10,"D. RENZETTI & M. CANNON"]]'),
    ('PE322','Don''t Don''t Go Away','Foxxie',NULL,160,160,'r6','[[0,1,"J. DREAD"],[1,2,"J. DREAD"],[2,4,"J. DREAD"],[3,10,"S. HANSON"],[4,3,"E. HOLNIKER"],[5,10,"E. HOLNIKER"],[6,10,"E. HOLNIKER"]]'),
    ('PE324','Elder God Shrine','E-Racer',NULL,138,138,'r6','[[0,1,"J. DREAD"],[1,3,"J. DREAD"],[2,5,"J. DREAD"],[3,9,"J. DREAD"],[4,6,"E. HOLNIKER"],[5,11,"N. PSYHOGIOS"],[6,9,"E. HOLNIKER"],[7,7,"E. HOLNIKER"]]'),
    ('PE327','Frozen','Celldweller',NULL,96,96,'r6','[[0,1,"E. HOLNIKER"],[1,4,"E. HOLNIKER"],[2,5,"E. HOLNIKER"],[3,9,"J. DREAD"],[4,4,"E. HOLNIKER"],[5,9,"E. HOLNIKER"]]'),
    ('PE335','I Think I Like That Sound','Kid Whatever',NULL,131,131,'r6','[[0,1,"E. HOLNIKER"],[1,4,"E. HOLNIKER"],[2,6,"E. HOLNIKER"],[3,9,"E. HOLNIKER"],[4,8,"E. HOLNIKER"],[5,10,"D. RENZETTI"]]'),
    ('PE336','Ika Uka','Jenny Rom',NULL,170.021,170.021,'r6','[[0,1,"K. PROCTOR"],[1,4,"K. PROCTOR"],[2,7,"K. PROCTOR"],[3,9,"E. HOLNIKER"],[4,5,"E. HOLNIKER"],[5,9,"S. HANSON"]]'),
    ('PE337','I''m Just a DJ','Ekowraith','Kyrn',71,142,'r6','[[0,1,"S. HANSON"],[1,3,"S. HANSON"],[2,7,"S. HANSON"],[3,9,"S. HANSON"],[4,6,"E. HOLNIKER"],[5,10,"E. HOLNIKER"]]'),
    ('PE339','In The Night','Scandalous',NULL,140.05,140.05,'r6','[[0,1,"E. HOLNIKER"],[1,2,"E. HOLNIKER"],[2,4,"E. HOLNIKER"],[3,10,"E. HOLNIKER"],[4,6,"E. HOLNIKER"],[5,9,"E. HOLNIKER"],[6,7,"E. HOLNIKER"]]'),
    ('PE341','Lolitabot','Lolitabot',NULL,175,175,'r6','[[0,1,"W. SMITH"],[1,5,"W. SMITH"],[2,7,"G. MARCHAN & W. SMITH"],[3,10,"F. PRINCE"],[4,4,"E. HOLNIKER"],[5,10,"S. HANSON"],[6,11,"D. RENZETTI"],[7,12,"S. HANSON"]]'),
    ('PE346','Mission Incredible','Bjorn Lynne',NULL,79.65,159.03,'r6','[[0,1,"S. HANSON"],[1,4,"S. HANSON"],[2,6,"S. HANSON"],[3,9,"S. HANSON"],[4,7,"M. CANNON"],[5,10,"D. RENZETTI"]]'),
    ('PE348','Oh Oh Oh Sexy Vampire','Fright Ranger',NULL,170,170,'r6','[[0,1,"K. PROCTOR"],[1,5,"S. HANSON"],[2,8,"S. HANSON"],[3,10,"E. HOLNIKER"],[4,4,"E. HOLNIKER"],[5,11,"E. HOLNIKER"],[6,10,"E. HOLNIKER"],[7,7,"E. HOLNIKER"]]'),
    ('PE349','One Step Higher','MePuma',NULL,140,140,'r6','[[0,1,"K. PROCTOR"],[1,4,"K. PROCTOR"],[2,6,"K. PROCTOR"],[3,9,"D. RENZETTI"],[4,5,"E. HOLNIKER"],[5,9,"E. HOLNIKER"]]'),
    ('PE350','Online','Bambee',NULL,137,137,'r6','[[0,1,"E. HOLNIKER"],[1,2,"E. HOLNIKER"],[2,3,"E. HOLNIKER"],[3,6,"E. HOLNIKER"],[4,2,"E. HOLNIKER"],[5,9,"D. RENZETTI"],[7,5,"S. HANSON"]]'),
    ('PE351','Operator','Miss Papaya',NULL,135,135,'r6','[[0,1,"E. HOLNIKER"],[1,4,"E. HOLNIKER"],[2,5,"E. HOLNIKER"],[3,9,"E. HOLNIKER"],[4,6,"E. HOLNIKER"],[5,8,"N. PSYHOGIOS"]]'),
    ('PE352','Photosynthesis','Zircon',NULL,118,118,'r6','[[0,1,"S. HANSON"],[1,3,"S. HANSON"],[2,7,"S. HANSON"],[3,10,"S. HANSON"],[4,6,"E. HOLNIKER"],[5,12,"J. DREAD"],[7,4,"M. CANNON"]]'),
    ('PE353','Pink Fuzzy Bunnies','Wonderboy',NULL,119.5,211,'r6','[[0,1,"E. HOLNIKER"],[1,7,"E. HOLNIKER"],[2,10,"E. HOLNIKER"],[3,14,"D. RENZETTI"],[4,8,"E. HOLNIKER"],[5,15,"E. HOLNIKER"],[8,20,"D. RENZETTI"]]'),
    ('PE362','Rock Robotic -OSX Mix-','Oscillator X',NULL,142,142,'r6','[[0,1,"G. MARCHAN"],[1,3,"G. MARCHAN"],[2,7,"G. MARCHAN"],[3,9,"G. MARCHAN"],[4,7,"E. HOLNIKER"],[5,9,"J. DREAD"],[6,9,"G. MARCHAN"],[7,8,"M. CANNON"]]'),
    ('PE369','Step On It','The DNC',NULL,105,105,'r6','[[0,1,"K. PROCTOR"],[1,4,"K. PROCTOR"],[2,7,"K. PROCTOR"],[3,8,"K. PROCTOR"],[4,3,"J. DREAD"],[5,9,"S. HANSON"],[6,5,"J. DREAD"],[7,10,"G. MARCHAN"]]'),
    ('PE370','Supremacy','KaW',NULL,69,138,'r6','[[0,1,"K. PROCTOR"],[1,3,"K. PROCTOR"],[2,7,"K. PROCTOR"],[3,10,"E. HOLNIKER"],[4,3,"E. HOLNIKER"],[5,11,"E. HOLNIKER"],[7,5,"E. HOLNIKER"]]'),
    ('PE371','Sweet Senorita','Miss Papaya',NULL,140,140,'r6','[[0,1,"E. HOLNIKER"],[1,3,"E. HOLNIKER"],[2,6,"E. HOLNIKER"],[3,9,"D. RENZETTI"],[4,7,"E. HOLNIKER"],[5,9,"N. PSYHOGIOS"]]'),
    ('PE372','Swing Baby Swing','The DNC',NULL,135,135,'r6','[[0,1,"J. DREAD"],[1,2,"J. DREAD"],[2,5,"J. DREAD"],[3,9,"S. HANSON"],[4,7,"G. MARCHAN"],[5,10,"D. RENZETTI"],[7,10,"S. HANSON"]]'),
    ('PE376','Terminal','Sanxion7',NULL,138,138,'r6','[[0,1,"K. PROCTOR"],[1,4,"K. PROCTOR"],[2,6,"K. PROCTOR"],[3,10,"K. PROCTOR & J. DREAD"],[4,5,"E. HOLNIKER"],[5,10,"D. RENZETTI"]]'),
    ('PE377','The Game of Love','Jenny Rom',NULL,170,170,'r6','[[0,1,"G. MARCHAN"],[1,4,"G. MARCHAN"],[2,6,"G. MARCHAN"],[3,9,"G. MARCHAN"],[4,6,"S. HANSON"],[5,9,"S. HANSON"]]'),
    ('PE379','The Neon Underground','Oscillator X',NULL,128,128,'r6','[[0,1,"E. HOLNIKER"],[1,4,"E. HOLNIKER"],[2,5,"E. HOLNIKER"],[3,9,"E. HOLNIKER"],[4,2,"E. HOLNIKER"],[5,9,"M. CANNON"]]'),
    ('PE380','The Next Step','Falling Down',NULL,135,135,'r6','[[0,1,"J. DREAD"],[1,2,"J. DREAD"],[2,5,"J. DREAD"],[3,11,"J. DREAD"],[4,2,"E. HOLNIKER"],[5,12,"J. DREAD"]]'),
    ('PE382','UFO Catcher','Initial P',NULL,179,179,'r6','[[0,1,"K. PROCTOR"],[1,5,"K. PROCTOR"],[2,7,"K. PROCTOR"],[3,9,"K. PROCTOR"],[4,9,"E. HOLNIKER"],[5,14,"D. RENZETTI"],[6,10,"D. RENZETTI"],[7,9,"M. CANNON"]]'),
    ('PE384','Wake Up','Kid Whatever',NULL,135.036,135.036,'r6','[[0,1,"E. HOLNIKER"],[1,4,"E. HOLNIKER"],[2,6,"E. HOLNIKER"],[3,10,"D. RENZETTI"],[4,6,"G. MARCHAN"],[5,9,"S. HANSON"]]'),
    ('PE385','Wanting You','Ekowraith',NULL,71.5,143,'r6','[[0,1,"W. SMITH"],[1,3,"W. SMITH"],[2,6,"W. SMITH"],[3,8,"K. PROCTOR"],[4,5,"E. HOLNIKER"],[5,9,"D. RENZETTI"]]'),
    ('PE387','Wham Bam Boogie','Bambee',NULL,139.01,139.01,'r6','[[0,1,"K. PROCTOR"],[1,4,"K. PROCTOR"],[2,5,"K. PROCTOR"],[3,9,"D. RENZETTI"],[4,3,"E. HOLNIKER"],[5,9,"E. HOLNIKER"],[6,1,"J. DREAD"],[7,1,"E. HOLNIKER"]]'),
    ('PE389','While Tha Rekkid Spinz','DJ Zombie',NULL,140,140,'r6','[[0,1,"E. HOLNIKER"],[1,2,"E. HOLNIKER"],[2,6,"E. HOLNIKER"],[3,10,"E. HOLNIKER"],[4,4,"E. HOLNIKER"],[5,10,"S. HANSON"],[7,8,"K. PROCTOR"]]'),
    ('PE391','You Bring The Rain','Oscillator X',NULL,140.9,140.9,'r6','[[0,1,"S. HANSON"],[1,3,"S. HANSON"],[2,6,"S. HANSON"],[3,9,"S. HANSON"],[4,3,"E. HOLNIKER"],[5,9,"E. HOLNIKER"],[7,9,"S. HANSON"]]');

CREATE TEMP TABLE _pro_finish_retail_rosters (songId INTEGER PRIMARY KEY, boundary TEXT, slots TEXT);
-- Slots: [role index, retail level, existing ID or credit, later level?, later patch?].
-- 'active' means the song already has its own modeled boundary.
-- The last five matches use Prex 3 and NX note grids, not just meters.
-- #466 matches the PRO Easy S1, not the separate 95-row PRO Normal S2.
-- See reports/pro-audit/catalog-completion/final-five/README.md.
INSERT INTO _pro_finish_retail_rosters VALUES
    (19,'active','[[1,2,128],[2,6,3129],[3,9,125],[4,6,126,5,"Encore"]]'),
    (23,'active','[[0,1,"K. WARD"],[1,2,"K. WARD"],[3,10,"N. PSYHOGIOS"],[5,11,"N. PSYHOGIOS"]]'),
    (27,'active','[[0,1,"K. WARD"],[3,8,181,9,"Encore"],[5,10,184]]'),
    (29,'active','[[1,3,3200],[2,6,196],[3,9,198],[4,7,3198]]'),
    (31,'active','[[1,3,6554],[2,6,212],[3,8,213],[4,5,6556]]'),
    (39,'active','[[1,3,265],[2,6,6465],[3,9,270],[4,6,264]]'),
    (42,'active','[[1,4,"K. WARD"],[2,6,"K. WARD"],[3,9,291],[5,10,294]]'),
    (45,'active','[[1,3,"K. WARD"],[2,6,311],[3,9,312],[4,7,308]]'),
    (70,'r6','[[0,1,466],[1,2,null],[2,5,464],[3,10,465],[4,2,467],[5,11,463]]'),
    (76,'r6','[[0,1,"K. WARD"],[1,4,500],[2,8,501],[3,14,503],[4,9,496],[5,15,498]]'),
    (277,'active','[[0,1,"K. WARD",2,"r14"],[1,3,"K. WARD",4,"r14"]]'),
    (406,'r6','[[0,1,"K. WARD"],[1,2,2371],[2,5,2369],[3,8,2368],[4,4,2372],[5,9,2370]]'),
    (427,'r6','[[0,1,"K. WARD"],[1,2,3523],[2,7,2465],[3,11,2464],[4,8,2468],[5,11,2467]]'),
    (498,'active','[[1,4,6525],[2,7,6526],[3,9,6527],[4,7,3135]]'),
    (542,'active','[[1,4,3630,3,"Encore"]]'),
    (543,'active','[[5,12,3649,11,"r14"]]'),
    (548,'active','[[3,11,3706,12,"Encore"],[5,13,3708,14,"r14"]]'),
    (883,'r6','[[0,1,"K. WARD"],[1,2,6702],[2,5,6703],[3,11,6704],[4,5,6705],[5,13,6706]]'),
    (892,'r6','[[0,1,"K. WARD"],[1,3,6843],[2,5,6844],[3,9,6845],[4,6,6846],[5,9,6847]]'),
    (1125,'r6','[[0,1,"K. WARD"],[1,2,9683],[2,5,9682],[3,10,9680],[4,5,9681],[5,11,9684]]'),
    (1163,'r6','[[0,1,"K. WARD"],[1,3,9849],[2,5,9848],[3,9,9846],[4,6,9847],[5,9,9850]]'),
    (1171,'r6','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,"K. WARD"],[3,7,9884],[4,5,9885],[5,8,9888]]'),
    (1175,'r6','[[0,1,"K. WARD"],[1,2,9906],[2,4,9905],[3,7,9903],[4,4,9904],[5,8,9907]]'),
    (1176,'r6','[[0,1,"K. WARD"],[1,3,9912],[2,6,9911],[3,10,9909],[4,4,9910],[5,12,9913]]'),
    (1177,'r6','[[0,1,"K. WARD"],[1,3,9919],[2,6,9918],[3,10,9916],[4,8,9917],[5,11,9920]]'),
    (1178,'r6','[[0,1,"K. WARD"],[1,3,9924],[2,4,9923],[3,9,9921],[4,4,9922],[5,9,9925]]'),
    (1179,'r6','[[0,1,"K. WARD"],[1,3,9929],[2,6,9928],[3,9,9926],[4,5,9927],[5,10,9930]]'),
    (1180,'r6','[[0,1,"K. WARD"],[1,2,9939],[2,5,9938],[3,13,9935],[4,3,9937],[5,11,9940]]'),
    (1181,'r6','[[0,1,"K. WARD"],[1,3,9944],[2,6,9943],[3,11,9941],[4,6,9942],[5,12,9945]]'),
    (1182,'r6','[[0,1,"K. WARD"],[1,3,9949],[2,5,9948],[3,9,9946],[4,5,9947],[5,10,9950]]'),
    (1183,'r6','[[0,1,"K. WARD"],[1,2,9959],[2,6,9958],[3,8,9956],[4,3,9957],[5,9,9960]]'),
    (1184,'r6','[[0,1,"K. WARD"],[1,2,9964],[2,5,9963],[3,9,9961],[4,4,9962],[5,10,9965]]'),
    (1210,'r6','[[0,1,null],[1,2,"K. WARD"],[2,6,10061],[3,9,10059],[4,5,10060],[5,11,10063]]'),
    (1211,'r6','[[0,1,"K. WARD"],[1,4,10067],[2,6,10066],[3,11,10064],[4,6,10065],[5,12,10068]]'),
    (1212,'active','[[1,3,10072],[2,5,10071],[3,10,10069],[4,7,10070]]'),
    (1214,'active','[[1,3,10084,4,"Encore"],[2,6,10083],[3,10,10081],[4,6,10082]]'),
    (1218,'r6','[[0,1,"K. WARD"],[1,2,10102],[2,5,10101],[3,10,10099],[4,5,10100],[5,10,10103]]'),
    (1225,'r6','[[0,1,"K. WARD"],[1,3,10138],[2,5,10137],[3,9,10135],[4,5,10136],[5,10,10139]]'),
    (1230,'r6','[[0,1,"K. WARD"],[1,3,10165],[2,5,10164],[3,7,10161],[4,5,10163],[5,9,10166]]'), -- Clon, not BanYa #27.
    (1248,'r6','[[0,1,"K. WARD"],[1,3,10258],[2,8,10256],[3,10,10253],[4,7,10255],[5,10,10259]]'),
    (1251,'active','[[1,2,10278],[2,6,10276],[3,8,10273],[4,6,10275]]'),
    (1253,'active','[[1,3,10290],[2,4,10288],[3,7,10285],[4,5,10287]]'),
    (1256,'r6','[[0,1,"K. WARD"],[1,3,"K. WARD"],[2,5,10307],[3,8,10305],[4,6,10306],[5,10,10309]]'),
    (1257,'r6','[[0,1,"K. WARD"],[1,3,10313],[2,7,10312],[3,9,10310],[4,5,10311],[5,10,10315]]'),
    (1261,'active','[[1,3,10333],[2,6,10332],[3,10,10329,9,"Encore"],[4,6,10331]]'),
    (1268,'active','[[1,3,10377],[2,6,10376],[3,9,10373],[4,7,10375]]');

CREATE TEMP TABLE _pro_finish_new_songs AS
SELECT x.*, (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY x.code) AS songId
FROM _pro_finish_new_rosters x;
INSERT INTO song (songId, cutId, internalTitle)
SELECT x.songId, c.cutId, x.title
FROM _pro_finish_new_songs x JOIN cut c ON c.internalTitle = 'Arcade';

CREATE TEMP VIEW _pro_finish_artist_credits AS
SELECT songId, artist AS title, 0 AS sortOrder, '' AS prefix FROM _pro_finish_new_songs
UNION ALL
SELECT songId, guest, 1, 'feat. ' FROM _pro_finish_new_songs WHERE guest IS NOT NULL;
INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _pro_finish_artist_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE a.internalTitle = x.title);
INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT x.songId, a.artistId, x.sortOrder, x.prefix
FROM _pro_finish_artist_credits x JOIN artist a ON a.internalTitle = x.title;
DROP VIEW _pro_finish_artist_credits;

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY x.songId),
       x.songId, l.languageId, x.title
FROM _pro_finish_new_songs x JOIN language l ON l.internalTitle = 'English';
INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY x.songId),
       x.songId, x.bpmMin, x.bpmMax FROM _pro_finish_new_songs x;
INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY x.songId),
       x.songId, c.categoryId
FROM _pro_finish_new_songs x JOIN category c ON c.internalTitle = 'WORLD MUSIC';
INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY x.songId),
       x.songId, '/img/card/' || x.code || '.png', 0 FROM _pro_finish_new_songs x;

CREATE TEMP VIEW _pro_finish_owners AS
SELECT songId, patch, 'INSERT' AS operationTitle, 'v1.03' AS boundary FROM _pro_finish_new_songs
UNION ALL
SELECT songId, 'Initial', 'CROSS', boundary FROM _pro_finish_retail_rosters WHERE boundary <> 'active';
CREATE TEMP VIEW _pro_finish_versions AS
SELECT patch, versionId FROM _pro_versions
UNION ALL SELECT patch, versionId FROM _inf_versions;

-- Link display values to the early snapshot, without editing the master
-- metadata of an existing song. Use its nearest prior reference per field.
CREATE TEMP VIEW _pro_finish_display AS
WITH refs(songId, field, variant, objectId, refId) AS (
    SELECT songId, 'title', languageId, songTitleId, versionId FROM songTitleVersion
    UNION ALL SELECT songId, 'bpm', 0, songBpmId, versionId FROM songBpmVersion
    UNION ALL SELECT songId, 'category', 0, songCategoryId, versionId FROM songCategoryVersion
    UNION ALL
    SELECT c.songId, 'card', 0, c.songCardId, e.versionId
    FROM songCardVersion e JOIN songCard c USING (songCardId) JOIN operation o USING (operationId)
    WHERE o.internalTitle <> 'DELETE'
), ranked AS (
    SELECT x.songId, r.field, r.variant, r.objectId, v.versionId,
           row_number() OVER (PARTITION BY x.songId,r.field,r.variant
             ORDER BY p.sortOrder >= v.sortOrder,
                      CASE WHEN p.sortOrder < v.sortOrder THEN -p.sortOrder ELSE p.sortOrder END,
                      r.objectId) AS priority
    FROM _pro_finish_owners x JOIN _pro_versions v USING (patch)
    JOIN refs r USING (songId) JOIN version p ON p.versionId = r.refId
    WHERE x.operationTitle = 'CROSS'
      -- Dignity has no Korean title reference in the Infinity model.
      AND NOT (x.songId = 76 AND r.field = 'title' AND r.variant IN (
          SELECT languageId FROM language WHERE internalTitle = 'Korean'
      ))
)
SELECT songId, field, variant, objectId, versionId FROM ranked WHERE priority = 1
UNION ALL
SELECT t.songId, 'title', t.languageId, t.songTitleId, v.versionId
FROM _pro_finish_new_songs x JOIN _pro_versions v USING (patch) JOIN songTitle t USING (songId)
UNION ALL
SELECT t.songId, 'bpm', 0, t.songBpmId, v.versionId
FROM _pro_finish_new_songs x JOIN _pro_versions v USING (patch) JOIN songBpm t USING (songId)
UNION ALL
SELECT t.songId, 'category', 0, t.songCategoryId, v.versionId
FROM _pro_finish_new_songs x JOIN _pro_versions v USING (patch) JOIN songCategory t USING (songId)
UNION ALL
SELECT t.songId, 'card', 0, t.songCardId, v.versionId
FROM _pro_finish_new_songs x JOIN _pro_versions v USING (patch) JOIN songCard t USING (songId);

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT objectId, songId, variant, versionId FROM _pro_finish_display WHERE field = 'title';
INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT objectId, songId, versionId FROM _pro_finish_display WHERE field = 'bpm';
INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT objectId, songId, versionId FROM _pro_finish_display WHERE field = 'category';
INSERT INTO songCardVersion (songCardId, versionId, operationId)
SELECT x.objectId, x.versionId, o.operationId FROM _pro_finish_display x
JOIN operation o ON o.internalTitle = 'EXISTS' WHERE x.field = 'card';
DROP VIEW _pro_finish_display;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, v.versionId, o.operationId, NULL
FROM _pro_finish_owners x JOIN _pro_versions v USING (patch)
JOIN operation o ON o.internalTitle = x.operationTitle
UNION ALL
SELECT x.songId, v.versionId, o.operationId, NULL
FROM _pro_finish_owners x JOIN _pro_finish_versions v ON v.patch = x.boundary
JOIN operation o ON o.internalTitle = 'DELETE';
DROP VIEW _pro_finish_owners;

CREATE TEMP TABLE _pro_finish_slots AS
WITH roles(roleIndex, mode, label) AS (
    VALUES (0,'S','EASY'), (1,'S','NORMAL'), (2,'S','HARD'), (3,'S','CRAZY'),
           (4,'D','FREESTYLE'), (5,'D','NIGHTMARE'), (6,'HDB','HALF-DOUBLE'),
           (7,'R','TWO PLAYERS'), (8,'R','FOUR PLAYERS')
), rows(songId, slotOrder, roleIndex, level, existingId, credit, patch, lateLevel, latePatch, boundary) AS (
    SELECT x.songId, j.key, j.value ->> 0, j.value ->> 1, NULL, j.value ->> 2,
           coalesce(j.value ->> 4, CASE WHEN x.patch = 'Initial' AND (j.value ->> 0) = 6
                                        THEN 'Encore' ELSE x.patch END),
           j.value ->> 3, 'Encore', coalesce(j.value ->> 5, 'v1.03')
    FROM _pro_finish_new_songs x CROSS JOIN json_each(x.slots) j
    UNION ALL
    SELECT x.songId, j.key, j.value ->> 0, j.value ->> 1,
           CASE WHEN json_type(j.value,'$[2]') = 'integer' THEN j.value ->> 2 END,
           CASE WHEN json_type(j.value,'$[2]') = 'text' THEN j.value ->> 2 END,
           'Initial', j.value ->> 3, j.value ->> 4,
           CASE WHEN x.boundary = 'r6' OR x.songId IN (19,45,1212,1214,1253,1261,1268)
                THEN 'r6' ELSE 'v1.03' END
    FROM _pro_finish_retail_rosters x CROSS JOIN json_each(x.slots) j
), ordered AS (
    -- Append the final five allocations without shifting assigned IDs.
    SELECT *, CASE WHEN (songId,roleIndex) IN ((70,1),(1176,5),(1180,3),(1230,1),(1230,3))
                   THEN 1 ELSE 0 END AS allocationOrder
    FROM rows
)
SELECT x.*, coalesce(x.existingId, (SELECT max(chartId) FROM chart)
                   + count(*) FILTER (WHERE x.existingId IS NULL)
                     OVER (ORDER BY x.allocationOrder,x.songId,x.slotOrder)) AS chartId,
       m.modeId, l.labelId, v.versionId
FROM ordered x JOIN roles n USING (roleIndex)
JOIN mode m ON m.internalAbbreviation = n.mode JOIN label l ON l.internalTitle = n.label
JOIN _pro_versions v USING (patch);

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _pro_finish_slots WHERE existingId IS NULL;
CREATE TEMP VIEW _pro_finish_step_credits AS
SELECT x.chartId, j.key AS sortOrder, j.value AS title
FROM _pro_finish_slots x CROSS JOIN json_each(replace(json_array(x.credit), ' & ', '","')) j
WHERE x.existingId IS NULL AND j.value IS NOT NULL;
INSERT INTO stepmaker (stepmakerId, internalTitle)
SELECT (SELECT max(stepmakerId) FROM stepmaker) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _pro_finish_step_credits) x
WHERE NOT EXISTS (SELECT 1 FROM stepmaker s WHERE s.internalTitle = x.title COLLATE NOCASE);
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT x.chartId, s.stepmakerId, x.sortOrder, CASE WHEN x.sortOrder = 0 THEN '' ELSE ' & ' END
FROM _pro_finish_step_credits x JOIN stepmaker s ON s.internalTitle = x.title COLLATE NOCASE;
DROP VIEW _pro_finish_step_credits;

INSERT INTO _chart_availability_input (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, x.versionId, o.operationId, NULL
FROM _pro_finish_slots x
JOIN operation o ON o.internalTitle = CASE WHEN x.existingId IS NULL THEN 'INSERT' ELSE 'CROSS' END
WHERE NOT EXISTS (
    SELECT 1 FROM _chart_availability_input e WHERE (e.chartId,e.versionId)=(x.chartId,x.versionId)
)
UNION ALL
SELECT x.chartId, v.versionId, o.operationId, NULL
FROM _pro_finish_slots x JOIN _pro_finish_versions v ON v.patch = x.boundary
JOIN operation o ON o.internalTitle = 'DELETE'
-- These four charts were already inherited from Initial before this audit.
WHERE x.chartId NOT IN (3630,3649,3706,3708)
AND NOT EXISTS (
    SELECT 1 FROM _chart_availability_input e WHERE (e.chartId,e.versionId)=(x.chartId,v.versionId)
);

CREATE TEMP VIEW _pro_finish_levels AS
SELECT x.chartId, x.versionId, x.modeId, d.difficultyId, x.allocationOrder
FROM _pro_finish_slots x JOIN difficulty d ON d.value = x.level
UNION ALL
SELECT x.chartId, v.versionId, x.modeId, d.difficultyId, x.allocationOrder
FROM _pro_finish_slots x JOIN _pro_versions v ON v.patch = x.latePatch
JOIN difficulty d ON d.value = x.lateLevel
UNION ALL
-- Beta meters retained at the retail boundary as a continuity assumption.
-- Append these rating objects after the existing groups to preserve IDs.
SELECT c.chartId, v.versionId, m.modeId, d.difficultyId, 2
FROM (VALUES (10858,'D',9), (10862,'S',6)) AS beta
JOIN chart c ON c.chartId = beta.column1 AND c.songId = 1368
JOIN _pro_versions v ON v.patch = 'r6'
JOIN mode m ON m.internalAbbreviation = beta.column2
JOIN difficulty d ON d.value = beta.column3;
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.allocationOrder,x.chartId,x.modeId,x.difficultyId),
       x.chartId, x.modeId, x.difficultyId
FROM (SELECT chartId, modeId, difficultyId, min(allocationOrder) AS allocationOrder
      FROM _pro_finish_levels GROUP BY chartId, modeId, difficultyId) x
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE (r.chartId,r.modeId,r.difficultyId)=(x.chartId,x.modeId,x.difficultyId)
);
INSERT INTO _chart_rating_input (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, x.chartId, x.versionId
FROM _pro_finish_levels x JOIN chartRating r USING (chartId,modeId,difficultyId)
WHERE 1
ON CONFLICT (chartId,versionId) DO UPDATE SET chartRatingId = excluded.chartRatingId;
DROP VIEW _pro_finish_levels;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY x.allocationOrder,x.chartId,x.labelId), x.chartId, x.labelId
FROM _pro_finish_slots x
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel l WHERE (l.chartId,l.labelId)=(x.chartId,x.labelId)
);
-- Do not accidentally introduce PRO role labels into independent
-- Infinity rosters for reused charts. Keep any already inherited label.
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, v.versionId, o.operationId
FROM _pro_finish_slots x JOIN chartLabel l USING (chartId,labelId)
JOIN _inf_versions v ON v.patch = 'v1.03' JOIN operation o ON o.internalTitle = 'DELETE'
WHERE x.existingId IS NOT NULL
AND EXISTS (
    SELECT 1 FROM _chart_availability_input e JOIN _inf_versions i USING (versionId)
    JOIN operation k USING (operationId)
    WHERE e.chartId = x.chartId AND k.internalTitle NOT IN ('DELETE','UPDATE')
)
AND NOT EXISTS (
    SELECT 1 FROM _chart_label_input e WHERE (e.chartLabelId,e.versionId)=(l.chartLabelId,v.versionId)
)
AND NOT coalesce((
    SELECT k.internalTitle <> 'DELETE'
    FROM _derived_versionAncestor a JOIN _chart_label_input e ON e.versionId = a.ancestorId
    JOIN operation k USING (operationId)
    WHERE a.versionId = v.versionId AND e.chartLabelId = l.chartLabelId
    ORDER BY a.ancestorSortOrder DESC LIMIT 1
), 0);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _pro_finish_slots x JOIN chartLabel l USING (chartId,labelId)
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE NOT EXISTS (
    SELECT 1 FROM _chart_label_input e WHERE (e.chartLabelId,e.versionId)=(l.chartLabelId,x.versionId)
);

DROP TABLE _pro_finish_slots;
DROP VIEW _pro_finish_versions;
DROP TABLE _pro_finish_new_songs;
DROP TABLE _pro_finish_new_rosters;
DROP TABLE _pro_finish_retail_rosters;

-- Convert the linked catalogs into events at the point of insertion:
-- compare each observation to the closest ancestor's state and emit only
-- what the patch adds or changes. Independent ratings, labels, removal,
-- return and notes still form separate events.
CREATE TEMP VIEW _catalog_versions AS
SELECT versionId FROM _pro_versions UNION ALL SELECT versionId FROM _inf_versions;

-- USB evidence sets the initial Infinity roster, not a second appearance
-- for songs already available from the PRO 2 parent. Keep the separate
-- display metadata regardless of whether an availability row is needed.
WITH boundary AS (
    SELECT s.songId, v.versionId, v.mixId, v.sortOrder, (
        SELECT o.internalTitle FROM _derived_versionAncestor a
        JOIN songVersion prior ON prior.versionId = a.ancestorId AND prior.songId = s.songId
        JOIN operation o USING (operationId)
        WHERE a.versionId = v.versionId AND a.ancestorId <> v.versionId AND o.internalTitle <> 'UPDATE'
        ORDER BY a.ancestorSortOrder DESC LIMIT 1
    ) AS priorOperation
    FROM _inf_usb_songs s JOIN _inf_versions v ON v.patch = 'v1.03'
)
INSERT INTO songVersion (songId, versionId, operationId)
SELECT x.songId, x.versionId, o.operationId
FROM boundary x JOIN operation o ON o.internalTitle = CASE
    WHEN x.priorOperation = 'DELETE' THEN 'REVIVE'
    WHEN EXISTS (
        SELECT 1 FROM songVersion prior JOIN version p USING (versionId) JOIN operation k USING (operationId)
        WHERE prior.songId = x.songId AND p.mixId <> x.mixId AND p.sortOrder < x.sortOrder
          AND k.internalTitle NOT IN ('DELETE','UPDATE')
    ) THEN 'CROSS'
    ELSE 'INSERT' END
WHERE x.priorOperation IS NULL OR x.priorOperation = 'DELETE';

-- Add the audited functional labels after the existing ID allocations.
-- The two early unlocks open with the documented v1.09 unlock sweep.
CREATE TEMP VIEW _inf_audited_labels AS
WITH labels(chartId, patch, labelTitle, operationTitle) AS (
    VALUES (3117,'v1.03','UNLOCK REQUIRED','INSERT'), (3577,'v1.03','UNLOCK REQUIRED','INSERT'),
           (3117,'v1.09','UNLOCK REQUIRED','DELETE'), (3577,'v1.09','UNLOCK REQUIRED','DELETE'),
           (3027,'v1.03','HALF-DOUBLE','INSERT'), (5013,'v1.10','HALF-DOUBLE','INSERT'),
           (5044,'v1.10','HALF-DOUBLE','INSERT'), (5052,'v1.10','HALF-DOUBLE','INSERT'),
           (5068,'v1.10','HALF-DOUBLE','INSERT'), (5079,'v1.10','HALF-DOUBLE','INSERT'),
           (5282,'v1.10','HALF-DOUBLE','INSERT'), (5311,'v1.10','HALF-DOUBLE','INSERT')
)
SELECT x.chartId, l.labelId, v.versionId, o.operationId
FROM labels x JOIN _inf_versions v USING (patch)
JOIN label l ON l.internalTitle = x.labelTitle JOIN operation o ON o.internalTitle = x.operationTitle;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY x.chartId, x.labelId),
       x.chartId, x.labelId
FROM (SELECT DISTINCT chartId,labelId FROM _inf_audited_labels) x
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel e WHERE (e.chartId,e.labelId)=(x.chartId,x.labelId)
);
INSERT INTO _chart_label_input (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, x.operationId
FROM _inf_audited_labels x JOIN chartLabel l USING (chartId,labelId);
DROP VIEW _inf_audited_labels;

-- A positive observation after DELETE reopens the same entry in this
-- lineage. In particular, an imported INSERT or CROSS must not describe
-- that transition as a debut. A boundary DELETE can be a catalog mask;
-- this only classifies the event, not the history of the actual cabinet.
UPDATE songVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
WHERE e.versionId IN (SELECT versionId FROM _catalog_versions)
  AND e.operationId IN (SELECT operationId FROM operation WHERE internalTitle IN ('INSERT','CROSS','EXISTS'))
  AND 'DELETE' = (
      SELECT k.internalTitle
      FROM _derived_versionAncestor a JOIN songVersion prior ON prior.versionId = a.ancestorId
      JOIN operation k ON k.operationId = prior.operationId
      WHERE a.versionId = e.versionId AND a.ancestorId <> a.versionId
        AND prior.songId = e.songId AND k.internalTitle <> 'UPDATE'
      ORDER BY a.ancestorSortOrder DESC LIMIT 1
  );

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
WITH observations AS (
    SELECT e.*, o.internalTitle, (
        SELECT k.internalTitle
        FROM _derived_versionAncestor a JOIN _chart_availability_input prior ON prior.versionId = a.ancestorId
        JOIN operation k ON k.operationId = prior.operationId
        WHERE a.versionId = e.versionId AND a.ancestorId <> a.versionId
          AND prior.chartId = e.chartId AND k.internalTitle <> 'UPDATE'
        ORDER BY a.ancestorSortOrder DESC LIMIT 1
    ) AS priorAvailability
    FROM _chart_availability_input e JOIN _catalog_versions USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT e.chartId, e.versionId,
       CASE WHEN e.priorAvailability = 'DELETE' AND e.internalTitle IN ('INSERT','CROSS','EXISTS')
            THEN (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE') ELSE e.operationId END,
       e.internalDescription
FROM observations e
WHERE NOT (
    e.versionId = (SELECT versionId FROM _inf_versions WHERE patch = 'v1.03')
    AND e.internalTitle = 'CROSS' AND e.internalDescription IS NULL
    AND coalesce(e.priorAvailability IN ('INSERT','CROSS','EXISTS','REVIVE'), 0)
)
AND (e.internalTitle <> 'EXISTS' OR e.internalDescription IS NOT NULL OR 1 IS NOT (
      SELECT k.internalTitle <> 'DELETE' AND prior.internalDescription IS NULL
      FROM _derived_versionAncestor a JOIN _chart_availability_input prior ON prior.versionId = a.ancestorId
      JOIN operation k ON k.operationId = prior.operationId
      WHERE a.versionId = e.versionId AND a.ancestorId <> a.versionId AND prior.chartId = e.chartId
      ORDER BY a.ancestorSortOrder DESC LIMIT 1
  ));

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT e.chartRatingId, e.chartId, e.versionId
FROM _chart_rating_input e JOIN _catalog_versions USING (versionId)
WHERE e.chartRatingId IS NOT (
      SELECT prior.chartRatingId
      FROM _derived_versionAncestor a JOIN _chart_rating_input prior ON prior.versionId = a.ancestorId
      WHERE a.versionId = e.versionId AND a.ancestorId <> a.versionId AND prior.chartId = e.chartId
      ORDER BY a.ancestorSortOrder DESC LIMIT 1
);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT e.chartLabelId, e.versionId, e.operationId, e.internalDescription
FROM _chart_label_input e JOIN _catalog_versions USING (versionId)
JOIN operation o USING (operationId)
WHERE o.internalTitle NOT IN ('INSERT', 'EXISTS') OR e.internalDescription IS NOT NULL OR 1 IS NOT (
    SELECT k.internalTitle <> 'DELETE' AND prior.internalDescription IS NULL
    FROM _derived_versionAncestor a JOIN _chart_label_input prior ON prior.versionId = a.ancestorId
    JOIN operation k ON k.operationId = prior.operationId
    WHERE a.versionId = e.versionId AND a.ancestorId <> a.versionId AND prior.chartLabelId = e.chartLabelId
    ORDER BY a.ancestorSortOrder DESC LIMIT 1
);

-- Remove the legacy chart links whose version rows were retired. Do not
-- remove label dictionary entries referenced by saved searches.
DELETE FROM chartLabel AS c
WHERE c.labelId IN (SELECT labelId FROM _legacy_source_labels)
  AND NOT EXISTS (SELECT 1 FROM chartLabelVersion v WHERE v.chartLabelId = c.chartLabelId);

DROP VIEW _catalog_versions;
DROP VIEW _chart_label_allocation_base;
DROP TABLE _inf_label_allocations;
DROP TABLE _legacy_source_labels;
DROP TABLE _chart_label_input;
DROP TABLE _chart_rating_input;
DROP TABLE _chart_availability_input;

DROP VIEW _pro_tail_charts;
DROP VIEW _pro_tail_songs;
DROP VIEW _pro_song_metadata;
DROP VIEW _pro_labels;
DROP VIEW _pro_ratings;
DROP VIEW _pro2_july_charts;
DROP TABLE _pro2_july_rosters;
DROP VIEW _pro_chart_keys;
DROP TABLE _pro_additional_charts;
DROP TABLE _pro_additional_songs;
DROP TABLE _pro_new_chart_ids;
DROP TABLE _pro_oasis;
DROP TABLE _pro_versions;

DROP TABLE _inf_retired_parent;
DROP VIEW _inf_song_metadata;
DROP VIEW _inf_labels;
DROP VIEW _inf_ratings;
DROP TABLE _inf_chart_tags;
DROP TABLE _inf_levels;
DROP TABLE _inf_rating_recoveries;
DROP TABLE _inf_open_v109;
DROP TABLE _inf_v110_menu;
DROP TABLE _inf_chart_events;
DROP TABLE _inf_initial_chart_baseline;
DROP VIEW _inf_song_catalog;
DROP TABLE _inf_initial_cuts;
DROP TABLE _inf_usb_songs;
DROP TABLE _inf_song_events;
DROP TABLE _inf_versions;

-- Replace inherited 0–0 placeholders across all mixes. Reuse a nonzero
-- range only for the same songId (including its cut); keep all BPM event
-- versions and leave existing nonzero assignments untouched.
WITH tempos(zeroId, knownId) AS (
    VALUES (5009,5010), (5097,5098), (5099,5100),
           (5131,5132), (5146,5147), (5156,5157)
)
UPDATE songBpmVersion AS e SET songBpmId = x.knownId
FROM tempos x JOIN songBpm z ON z.songBpmId = x.zeroId
JOIN songBpm b ON b.songBpmId = x.knownId AND b.songId = z.songId
WHERE (e.songBpmId,e.songId) = (z.songBpmId,z.songId)
  AND (z.bpmMin,z.bpmMax) = (0,0) AND b.bpmMin > 0 AND b.bpmMax > 0;

-- For cuts with no nonzero local row, read the stock chart timing:
-- 1047: nominal musical segments of S17/D17, excluding scroll gimmicks.
-- 1093: sustained tempos of TRAIN S17, not the terminal 1 BPM marker.
-- E56: base 97 BPM of the timed NX2 Full Song S8, not Arcade E17.
-- https://github.com/thedaryen/PIU-Simfiles/tree/8e396434d42000249c187edc0aa8cf7a3915bb9a
WITH tempos(songBpmId, songId, low, high) AS (
    VALUES (5370,386,89,137), (5841,863,130.5,136), (6174,1195,97,97)
)
UPDATE songBpm AS b SET bpmMin = x.low, bpmMax = x.high
FROM tempos x
WHERE (b.songBpmId,b.songId) = (x.songBpmId,x.songId) AND (b.bpmMin,b.bpmMax) = (0,0);

DELETE FROM songBpm
WHERE songBpmId IN (5009,5031,5097,5099,5131,5146,5156)
  AND (bpmMin,bpmMax) = (0,0)
  AND NOT EXISTS (SELECT 1 FROM songBpmVersion e WHERE e.songBpmId = songBpm.songBpmId);

COMMIT;
