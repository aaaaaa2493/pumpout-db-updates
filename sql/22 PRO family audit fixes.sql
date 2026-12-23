-- Iteration 22: chart and credit corrections from the per-song PRO family audit.
-- Apply after 21: sqlite3 -bail DATABASE < FILE
-- Add findings to the matching input list below. Keep allocated chart IDs
-- stable so an expanded copy of this file can be run on the same database.
-- Evidence: audit/pro-pro2-infinity.md.

BEGIN IMMEDIATE;

CREATE TEMP VIEW _audit22_version AS
SELECT v.internalTitle AS patch, v.versionId
FROM version v JOIN mix m USING (mixId)
WHERE m.internalTitle IN ('PRO', 'PRO 2', 'Infinity');

CREATE TEMP TABLE _audit22_requires_patch21 (
    versionId INTEGER NOT NULL
);
INSERT INTO _audit22_requires_patch21
VALUES ((SELECT versionId FROM _audit22_version WHERE patch = 'v1.03'));
DROP TABLE _audit22_requires_patch21;

-- Withdraw course-only rows that were entered as regular charts.
CREATE TEMP TABLE _audit22_withdrawn_chart AS
SELECT chartId FROM chart WHERE (chartId, songId) = (11401, 721)
UNION ALL
SELECT c.chartId
FROM chart c JOIN chartVersion e USING (chartId)
JOIN chartRatingVersion r USING (chartId, versionId)
JOIN chartRating a USING (chartId, chartRatingId)
JOIN chartStepmaker s USING (chartId)
JOIN _audit22_version v USING (versionId)
JOIN operation o USING (operationId)
WHERE (c.chartId, c.songId) = (10720, 210)
  AND v.patch = 'v1.10' AND o.internalTitle = 'INSERT' AND e.internalDescription IS NULL
  AND (a.chartRatingId, a.modeId, a.difficultyId) = (54052, 1, 17)
  AND (s.stepmakerId, s.sortOrder, s.prefix) = (124, 0, '')
  AND NOT EXISTS (SELECT 1 FROM chartLabel l WHERE l.chartId = c.chartId)
  AND NOT EXISTS (SELECT 1 FROM chartVersion x WHERE x.chartId = c.chartId AND x.versionId <> v.versionId)
  AND NOT EXISTS (SELECT 1 FROM chartRating x WHERE x.chartId = c.chartId AND x.chartRatingId <> a.chartRatingId)
  AND NOT EXISTS (
      SELECT 1 FROM chartRatingVersion x
      WHERE (x.chartId = c.chartId OR x.chartRatingId = a.chartRatingId)
        AND (x.chartId, x.chartRatingId, x.versionId) <> (c.chartId, a.chartRatingId, v.versionId)
  )
  AND NOT EXISTS (SELECT 1 FROM chartStepmaker x WHERE x.chartId = c.chartId AND x.stepmakerId <> s.stepmakerId);

-- Undo the Music Train labels if an earlier copy of 22 was applied.
CREATE TEMP VIEW _audit22_withdrawn_train_label AS
WITH fixes(chartLabelId, chartId, songId, allocationOrder) AS (
    VALUES
        (38113,  947, 161, NULL),  -- Pre-existing association; keep its other events.
        (45517, 5349, 726, 11404),
        (45520,   18,   4, 11406),
        (45530, 2995, 488, 11411)
)
SELECT * FROM fixes;

DELETE FROM chartLabelVersion
WHERE chartLabelId IN (
    SELECT x.chartLabelId FROM _audit22_withdrawn_train_label x
    JOIN chart c USING (chartId, songId)
    JOIN chartLabel l USING (chartLabelId, chartId)
    JOIN label n USING (labelId)
    WHERE n.internalTitle = 'MUSIC TRAIN'
)
AND versionId = (SELECT versionId FROM _audit22_version WHERE patch = 'v1.10')
AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
AND internalDescription IS NULL;

DELETE FROM chartLabel
WHERE (chartLabelId, chartId) IN (
    SELECT x.chartLabelId, x.chartId FROM _audit22_withdrawn_train_label x
    JOIN chart c USING (chartId, songId)
    WHERE x.allocationOrder IS NOT NULL
)
AND labelId = (SELECT labelId FROM label WHERE internalTitle = 'MUSIC TRAIN')
AND NOT EXISTS (
    SELECT 1 FROM chartLabelVersion e WHERE e.chartLabelId = chartLabel.chartLabelId
);

DELETE FROM chartLabelVersion
WHERE chartLabelId IN (
    SELECT chartLabelId FROM chartLabel JOIN _audit22_withdrawn_chart USING (chartId)
);
DELETE FROM chartLabel WHERE chartId IN _audit22_withdrawn_chart;
DELETE FROM chartRatingVersion WHERE chartId IN _audit22_withdrawn_chart;
DELETE FROM chartRating
WHERE chartId IN _audit22_withdrawn_chart
  AND NOT EXISTS (
      SELECT 1 FROM chartRatingVersion e WHERE e.chartRatingId = chartRating.chartRatingId
  );
DELETE FROM chartStepmaker WHERE chartId IN _audit22_withdrawn_chart;
DELETE FROM chartVersion WHERE chartId IN _audit22_withdrawn_chart;
DELETE FROM chart WHERE chartId IN _audit22_withdrawn_chart;
DROP TABLE _audit22_withdrawn_chart;

-- Merge duplicate IDs into the original BanYa Hard Mix, Ladybug and Pop The Track patterns.
-- Retain rating and label IDs so their version events stay attached.
CREATE TEMP TABLE _audit22_chart_merge (
    oldId INTEGER PRIMARY KEY,
    canonicalId INTEGER NOT NULL UNIQUE
);
WITH matches(oldId, canonicalId, songId) AS (
    VALUES (10687, 5181, 706), (10685, 5182, 706), (10686, 5183, 706),
           (10721, 1572, 268), (10716, 1231, 210)
)
INSERT OR ROLLBACK INTO _audit22_chart_merge
SELECT old.chartId, canonical.chartId
FROM matches x JOIN chart old ON (old.chartId, old.songId) = (x.oldId, x.songId)
LEFT JOIN chart canonical ON canonical.chartId = x.canonicalId AND canonical.songId = old.songId;

-- Preserve earlier duplicate attributions in the v1.10 event.
CREATE TEMP VIEW _audit22_merge_credit AS
WITH credits(oldId, stepmakerId, description) AS (
    VALUES
        (10721, 13, 'The Infinity Routine List credits this slot to MAXANGEL.'),
        (10716, 57, 'The duplicate was catalogued with an ANDAMIRO credit.')
)
SELECT x.oldId AS chartId, s.stepmakerId, e.versionId, x.description
FROM credits x JOIN _audit22_chart_merge m USING (oldId)
JOIN chartStepmaker s ON (s.chartId, s.stepmakerId, s.sortOrder, s.prefix) = (x.oldId, x.stepmakerId, 0, '')
JOIN chartVersion e ON e.chartId = x.oldId
JOIN _audit22_version v USING (versionId)
WHERE v.patch = 'v1.10';

UPDATE chartVersion AS e
SET internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '')
                          || x.description
FROM _audit22_merge_credit x
WHERE (e.chartId, e.versionId) = (x.chartId, x.versionId)
  AND instr(coalesce(e.internalDescription, ''), x.description) = 0;

DELETE FROM chartStepmaker
WHERE (chartId, stepmakerId) IN (
    SELECT x.chartId, x.stepmakerId FROM _audit22_merge_credit x
    JOIN chartVersion e USING (chartId, versionId)
    WHERE instr(e.internalDescription, x.description) > 0
);
DROP VIEW _audit22_merge_credit;

UPDATE OR ROLLBACK chartVersion AS e SET chartId = x.canonicalId
FROM _audit22_chart_merge x WHERE e.chartId = x.oldId;
UPDATE OR ROLLBACK chartRating AS r SET chartId = x.canonicalId
FROM _audit22_chart_merge x WHERE r.chartId = x.oldId;
UPDATE OR ROLLBACK chartRatingVersion AS e SET chartId = x.canonicalId
FROM _audit22_chart_merge x WHERE e.chartId = x.oldId;
UPDATE OR ROLLBACK chartLabel AS l SET chartId = x.canonicalId
FROM _audit22_chart_merge x WHERE l.chartId = x.oldId;

-- Drop only identical copies of a credit. Any conflicting row rolls back.
DELETE FROM chartStepmaker AS old
WHERE EXISTS (
    SELECT 1 FROM _audit22_chart_merge x JOIN chartStepmaker canonical ON canonical.chartId = x.canonicalId
    WHERE old.chartId = x.oldId
      AND (old.stepmakerId, old.sortOrder, old.prefix) = (canonical.stepmakerId, canonical.sortOrder, canonical.prefix)
);
UPDATE OR ROLLBACK chartStepmaker AS s SET chartId = x.canonicalId
FROM _audit22_chart_merge x WHERE s.chartId = x.oldId;

UPDATE chartVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS')
WHERE chartId IN (SELECT canonicalId FROM _audit22_chart_merge)
  AND versionId = (SELECT versionId FROM _audit22_version WHERE patch = 'v1.10')
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');
DELETE FROM chart WHERE chartId IN (SELECT oldId FROM _audit22_chart_merge);
DROP TABLE _audit22_chart_merge;

-- Replace the old uncertainty in Ladybug's r14 update now that R7 is known.
UPDATE chartVersion AS e
SET internalDescription = 'Routine updated; rerated to R7.'
FROM chart c JOIN _audit22_version v ON v.patch = 'r14'
WHERE (c.chartId, c.songId) = (3702, 268) AND (e.chartId, e.versionId) = (c.chartId, v.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'UPDATE')
  AND e.internalDescription = 'Routine updated; no exact r14 rerate established.';

-- Pine Nut's quest pattern was playable in Fiesta 2 before the Infinity crossover.
WITH events(versionId, operation) AS (
    VALUES (21, 'INSERT'), (1, 'DELETE') -- Fiesta 2 v1.51 and Prime Initial.
)
INSERT INTO chartVersion (chartId, versionId, operationId)
SELECT c.chartId, e.versionId, o.operationId
FROM chart c CROSS JOIN events e
JOIN version v USING (versionId) JOIN operation o ON o.internalTitle = e.operation
WHERE (c.chartId, c.songId) = (5061, 190)
ON CONFLICT (chartId, versionId) DO NOTHING;

UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS')
FROM chart c, _audit22_version v
WHERE (e.chartId, c.songId, e.versionId) = (5061, 190, v.versionId)
  AND c.chartId = e.chartId AND v.patch = 'v1.10'
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

-- Correct English titles at their PRO-family debuts and keep later title events.
CREATE TEMP VIEW _audit22_title_fix AS
WITH fixes(songId, patch, oldTitleId, newTitleId, title) AS (
    VALUES
        (1253, 'Initial', 11280, 11626, 'Let the Sunshine'),
        ( 566, 'r6',       9913, 11627, 'Man vs Mountain'),
        (  53, 'Initial',  9408, 11628, 'Try to B.P.M - Love is a Danger Zone'),
        (  50, 'Initial',  9405, 11629, 'Love is a Danger Zone 2'),
        ( 763, 'Encore',  11296, 11630, 'Can Can'),
        (  35, 'Initial',  9390, 11631, 'Will o'' the Wisp'),
        (  68, 'Initial',  9423, 11632, 'X-Treme'),
        (  59, 'Initial',  9414, 11633, 'Treme-Vook of the War'),
        ( 406, 'Initial',  9754, 11634, 'Sam-I-Am')
)
SELECT t.songId, t.languageId, t.versionId, x.oldTitleId, x.newTitleId, x.title
FROM fixes x JOIN _audit22_version v USING (patch)
JOIN songTitleVersion t ON (t.songId, t.versionId, t.songTitleId) = (x.songId, v.versionId, x.oldTitleId)
JOIN language l USING (languageId)
WHERE l.code = 'en';

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT x.newTitleId, x.songId, x.languageId, x.title
FROM _audit22_title_fix x
WHERE NOT EXISTS (
    SELECT 1 FROM songTitle n WHERE (n.songId, n.languageId, n.title) = (x.songId, x.languageId, x.title)
);

UPDATE songTitleVersion AS t SET songTitleId = n.songTitleId
FROM _audit22_title_fix x JOIN songTitle n USING (songId, languageId, title)
WHERE (t.songTitleId, t.songId, t.languageId, t.versionId) = (x.oldTitleId, x.songId, x.languageId, x.versionId);
DROP VIEW _audit22_title_fix;

-- Fix the spelling of the existing Infinity title in place.
UPDATE song
SET internalTitle = 'The Best It''s Gonna Get'
WHERE songId = 585 AND internalTitle = 'The Best It''s Gonna'' Get';

UPDATE songTitle
SET title = 'The Best It''s Gonna Get'
WHERE (songTitleId, songId, languageId) = (9932, 585, 22)
  AND title = 'The Best It''s Gonna'' Get';

-- Chimera was unlockable in PRO before carrying over to PRO 2.
UPDATE songVersion AS e
SET versionId = initial.versionId,
    internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '')
                          || 'Unlock condition: Enter 513979535 on the PRO results screen.'
FROM _audit22_version old, _audit22_version initial
WHERE e.songId = 102 AND e.versionId = old.versionId
  AND old.patch = 'r6' AND initial.patch = 'Initial'
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS');

-- Move song availability and the explicitly affected versioned metadata.
CREATE TEMP VIEW _audit22_song_debut_move AS
WITH fixes(songId, oldPatch, newPatch, operation) AS (
    VALUES (1388, 'r6', 'Initial', 'INSERT'), (131, 'v1.05', 'v1.03', 'CROSS'),
           (77, 'v1.05', 'v1.03', 'CROSS')
)
SELECT x.songId, old.versionId AS oldVersionId, new.versionId AS newVersionId, o.operationId
FROM fixes x JOIN _audit22_version old ON old.patch = x.oldPatch
JOIN _audit22_version new ON new.patch = x.newPatch
JOIN operation o ON o.internalTitle = x.operation;

UPDATE OR ROLLBACK songVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x
WHERE (e.songId, e.versionId, e.operationId) = (x.songId, x.oldVersionId, x.operationId);

UPDATE OR ROLLBACK songBpmVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x WHERE (e.songId, e.versionId) = (x.songId, x.oldVersionId);

UPDATE OR ROLLBACK songCategoryVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x WHERE (e.songId, e.versionId) = (x.songId, x.oldVersionId);

UPDATE OR ROLLBACK songTitleVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x
WHERE x.songId IN (77, 1388) AND (e.songId, e.versionId) = (x.songId, x.oldVersionId);

UPDATE OR ROLLBACK songCardVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x JOIN songCard c USING (songId)
WHERE x.songId = 1388 AND (e.songCardId, e.versionId) = (c.songCardId, x.oldVersionId);

UPDATE OR ROLLBACK songGameIdentifierVersion AS e SET versionId = x.newVersionId
FROM _audit22_song_debut_move x JOIN songGameIdentifier i USING (songId)
WHERE x.songId = 1388 AND (e.songGameIdentifierId, e.versionId) = (i.songGameIdentifierId, x.oldVersionId);
DROP VIEW _audit22_song_debut_move;

-- These Full Song cuts debuted as Gauntlet stages and carried over to normal play.
CREATE TEMP VIEW _audit22_full_song_course AS
WITH fixes(songId, chartId, patch) AS (
    VALUES (598, 4261, 'r14'), (602, 4273, 'r14'), (603, 4274, 'r12'),
           (606, 4284, 'r12')
)
SELECT c.songId, c.chartId, debut.versionId AS debutVersionId, infinity.versionId AS infinityVersionId
FROM fixes x JOIN chart c USING (songId, chartId)
JOIN _audit22_version debut USING (patch)
JOIN _audit22_version infinity ON infinity.patch = 'v1.03';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT x.songId, x.debutVersionId, o.operationId, 'Available only as a Gauntlet course stage.'
FROM _audit22_full_song_course x JOIN operation o ON o.internalTitle = 'INSERT'
WHERE 1
ON CONFLICT (songId, versionId) DO NOTHING;

UPDATE songVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'UPDATE'),
    internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '')
                          || 'Available for normal play.'
FROM _audit22_full_song_course x
WHERE (e.songId, e.versionId) = (x.songId, x.infinityVersionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'UPDATE'),
    internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '')
                          || 'Available as a separately selectable chart.'
FROM _audit22_full_song_course x
WHERE (e.chartId, e.versionId) = (x.chartId, x.infinityVersionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT e.songBpmId, x.songId, x.debutVersionId
FROM _audit22_full_song_course x JOIN songBpmVersion e ON (e.songId, e.versionId) = (x.songId, x.infinityVersionId)
WHERE 1
ON CONFLICT (songId, versionId) DO NOTHING;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT e.songCategoryId, x.songId, x.debutVersionId
FROM _audit22_full_song_course x JOIN songCategoryVersion e ON (e.songId, e.versionId) = (x.songId, x.infinityVersionId)
WHERE 1
ON CONFLICT (songId, versionId) DO NOTHING;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT e.songTitleId, x.songId, e.languageId, x.debutVersionId
FROM _audit22_full_song_course x JOIN songTitleVersion e ON (e.songId, e.versionId) = (x.songId, x.infinityVersionId)
WHERE 1
ON CONFLICT (songId, languageId, versionId) DO NOTHING;
DROP VIEW _audit22_full_song_course;

-- Document song unlocks on their debuts without replacing other notes.
WITH notes(songId, patch, operation, description) AS (
    VALUES
        ( 713, 'v1.10',   'INSERT', 'Unlock condition: Pass The Last Audition mission.'),
        ( 565, 'r14',     'INSERT', 'Unlock condition: Enter ↙ ↘ ↙ ↘ ↖ ↗ ↖ ↗ ● ↘ ↖ ↗ ↙ ● ● on any results screen.'),
        ( 600, 'v1.03',   'INSERT', 'Unlock condition: Pass [Kahru]-1 in Mission Zone 1.'),
        ( 571, 'r14',     'INSERT', 'Unlock condition: Enter 1, 7, 5, 9, 3, 9, 5, 7, 1, 5, 3, 9, 7, 1+3 on the results screen.'),
        (1388, 'Initial', 'INSERT', 'Unlock condition: Enter 13591353 on the results screen.'),
        ( 273, 'Initial', 'INSERT', 'Unlock condition: Enter DL, C, UR, DL, C, UR, DL+UR, DL+UR, UL+DR, DL+UR on the results screen.'),
        ( 578, 'r14',     'INSERT', 'Unlock condition: Hold both menu arrow buttons and enter UL, UR, UL, UR, C, C, C on the pad at the results screen.'),
        ( 108, 'Initial', 'CROSS',  'Unlock condition: After passing a song, enter 7+9, 5, 1+3, 5, 1+7, 5, 3+9, 5 on the results screen.'),
        ( 209, 'Initial', 'INSERT', 'Unlock condition: Enter DL+DR, UL, UR, C, UR, UL, UR on the results screen.')
)
UPDATE songVersion AS e
SET internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '') || x.description
FROM notes x JOIN _audit22_version v USING (patch)
JOIN operation o ON o.internalTitle = x.operation
WHERE (e.songId, e.versionId) = (x.songId, v.versionId)
  AND e.operationId = o.operationId
  AND instr(coalesce(e.internalDescription, ''), x.description) = 0;

-- Record when each song becomes available without the results-screen code.
WITH fixes(songId, patch) AS (
    VALUES (571, 'v1.03'), (1388, 'r6'), (273, 'r6'), (108, 'r6'), (209, 'r6')
)
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, 'Available for normal play.'
FROM fixes x JOIN song s USING (songId)
JOIN _audit22_version v USING (patch)
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE 1
ON CONFLICT (songId, versionId) DO NOTHING;

-- Record the confirmed method for Swing the House if no condition is already recorded.
UPDATE songVersion AS e
SET internalDescription = 'Unlock condition: Enter a code on the results screen.'
FROM _audit22_version v
WHERE (e.songId, e.versionId) = (575, v.versionId) AND v.patch = 'r14'
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
  AND nullif(e.internalDescription, '') IS NULL;

-- Mark when song unlock requirements begin and end in the PRO branch.
WITH fixes(songLabelId, songId) AS (
    VALUES (51, 565), (52, 57)
)
INSERT INTO songLabel (songLabelId, songId, labelId)
SELECT x.songLabelId, s.songId, l.labelId
FROM fixes x JOIN song s USING (songId)
JOIN label l ON l.internalTitle = 'UNLOCK REQUIRED'
WHERE 1
ON CONFLICT (songId, labelId) DO NOTHING;

WITH fixes(songId, patch, operation) AS (
    VALUES (565, 'r14', 'INSERT'), (565, 'v1.03', 'DELETE'),
           (57, 'Initial', 'INSERT'), (57, 'r6', 'DELETE')
)
INSERT INTO songLabelVersion (songLabelId, versionId, operationId)
SELECT sl.songLabelId, v.versionId, o.operationId
FROM fixes x JOIN _audit22_version v USING (patch)
JOIN operation o ON o.internalTitle = x.operation
JOIN label l ON l.internalTitle = 'UNLOCK REQUIRED'
JOIN songLabel sl ON (sl.songId, sl.labelId) = (x.songId, l.labelId)
WHERE 1
ON CONFLICT (songLabelId, versionId) DO NOTHING;

-- Preserve the PRO code in its debut note and record its removal in PRO 2.
INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, o.operationId, 'Available without the PRO unlock code.'
FROM song s JOIN _audit22_version v ON v.patch = 'r6'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE s.songId = 57
ON CONFLICT (songId, versionId) DO NOTHING;

-- MAWARU INFINITY: correct the mission name in the song's unlock note.
UPDATE songVersion AS e
SET internalDescription = replace(e.internalDescription, 'TaroNukable!!', 'Taronukable!')
FROM _audit22_version v
WHERE e.songId = 725 AND e.versionId = v.versionId AND v.patch = 'v1.10'
  AND instr(e.internalDescription, 'TaroNukable!!') > 0;

-- Move chart-specific changelog notes off the song and onto the named chart.
CREATE TEMP VIEW _audit22_chart_update AS
WITH fixes(songId, chartId, patch, description) AS (
    VALUES
        (173, 1002, 'v1.07', 'Fixed the speed issue on S18; the changelog does not identify a chart ID.')
)
SELECT e.songId, c.chartId, e.versionId, e.operationId, e.internalDescription
FROM fixes x JOIN chart c USING (songId, chartId)
JOIN _audit22_version v USING (patch)
JOIN songVersion e USING (songId, versionId)
JOIN operation o USING (operationId)
WHERE o.internalTitle = 'UPDATE' AND e.internalDescription = x.description;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT chartId, versionId, operationId, internalDescription
FROM _audit22_chart_update
WHERE 1
ON CONFLICT (chartId, versionId) DO NOTHING;

DELETE FROM songVersion
WHERE (songId, versionId) IN (
    SELECT x.songId, x.versionId
    FROM _audit22_chart_update x
    JOIN chartVersion e USING (chartId, versionId, operationId, internalDescription)
);
DROP VIEW _audit22_chart_update;

-- Correct displayed tempos without changing song or chart availability.
CREATE TEMP VIEW _audit22_bpm_fix AS
WITH fixes(songId, patch, songBpmId, bpmMin, bpmMax) AS (
    VALUES
        (111, 'v1.03', 6413, 50, 162),
        (414, 'v1.03', 6414, 121, 121),
        (264, 'Initial', 6415, 49, 196),
        (266, 'r6',      6416, 30, 140), -- Rockhill restores 140 in Infinity.
        (266, 'v1.03',   5257, 140, 140),
        ( 67, 'r6',      6417, 169.980, 169.980), -- Pump me Amadeus already restores 170 in v1.03.
        ( 57, 'Initial', 6418, 68, 136),
        ( 57, 'v1.03',   6418, 68, 136),
        (104, 'Initial', 6419, 208, 208), -- Gun Rock already restores 104 in Infinity.
        (1163, 'Initial', 6420, 106, 106),
        ( 100, 'Initial', 6421, 61, 122), -- Witch Doctor #1 already restores 122 in Infinity.
        ( 606, 'r12',     6422, 150, 300), -- Z Full Song uses the PRO 2 display range in Exclusives.
        ( 209, 'Initial', 6423,  68, 603),
        ( 209, 'v1.03',   6423,  68, 603)
)
SELECT s.songId, v.versionId, x.songBpmId, x.bpmMin, x.bpmMax
FROM fixes x JOIN song s USING (songId)
JOIN _audit22_version v USING (patch);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT songBpmId, songId, bpmMin, bpmMax FROM _audit22_bpm_fix
WHERE 1
ON CONFLICT (songId, bpmMin, bpmMax) DO NOTHING;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, x.songId, x.versionId
FROM _audit22_bpm_fix x JOIN songBpm b USING (songId, bpmMin, bpmMax)
WHERE 1
ON CONFLICT (songId, versionId) DO UPDATE SET songBpmId = excluded.songBpmId
WHERE songBpmVersion.songBpmId <> excluded.songBpmId;
DROP VIEW _audit22_bpm_fix;

-- Hypnosis was removed from PRO 2 and returned at the Infinity boundary.
CREATE TEMP VIEW _audit22_song_return AS
WITH fixes(songId, patch, operation) AS (
    VALUES (16, 'r6', 'DELETE'), (16, 'v1.03', 'REVIVE')
)
SELECT s.songId, v.versionId, x.operation
FROM fixes x JOIN song s USING (songId)
JOIN _audit22_version v USING (patch);

INSERT INTO songVersion (songId, versionId, operationId)
SELECT x.songId, x.versionId, o.operationId
FROM _audit22_song_return x JOIN operation o ON o.internalTitle = x.operation
WHERE 1
ON CONFLICT (songId, versionId) DO NOTHING;

-- Ignition Starts and Everybody left at the PRO 2 boundary, along with their charts below.
UPDATE OR ROLLBACK songVersion AS e
SET versionId = new.versionId
FROM _audit22_version old, _audit22_version new
WHERE e.songId IN (15, 1251) AND e.versionId = old.versionId
  AND old.patch = 'v1.03' AND new.patch = 'r6'
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE');

-- Move availability and labels from the old snapshot.
-- Move the rating too unless it changes at the old snapshot.
-- Subsequent events, including removals, stay in place.
CREATE TEMP TABLE _audit22_move AS
WITH fixes(chartId, songId, oldPatch, newPatch, moveRating) AS (
    VALUES
        (10895, 1376, 'r14',    'r6',     1), -- All Of The World S9; documented before r13.
        (11036, 1380, 'Encore', 'R5',     1), -- Art City HDB4; documented in the R5 roster.
        ( 3808,  553, 'r14',    'r6',     1), -- Bang the Bass HDB6 and Routine 4 use the song's modeled r6 boundary.
        ( 3809,  553, 'r14',    'r6',     1),
        (10869, 1370, 'r12',    'r6',     1), -- Back in Boogie Town HDB8 and Routine 3 predate r12.
        (10870, 1370, 'r14',    'r6',     1),
        ( 2974,  213, 'v1.09',  'v1.05',  1), -- Baroque Virus S2, S7, S14 and D7 are visible in v1.05.
        ( 2975,  213, 'v1.09',  'v1.05',  1),
        ( 2976,  213, 'v1.09',  'v1.05',  1),
        ( 2977,  213, 'v1.09',  'v1.05',  1),
        ( 3187,   26, 'v1.03',  'Encore', 0), -- Beat of The War starts at HDB7; Infinity rerates it to HDB9.
        ( 3816,  279, 'r14',    'r6',     1), -- Be Alive Routine was shown before r14.
        (10896, 1377, 'r14',    'r6',     1), -- Boom Digi Da: all six slots were visible before r14.
        (10897, 1377, 'r14',    'r6',     1),
        (10899, 1377, 'r14',    'r6',     1),
        (10900, 1377, 'r14',    'r6',     1),
        (10901, 1377, 'r14',    'r6',     1),
        (10902, 1378, 'r14',    'r6',     1), -- Breathing You In: all seven slots were visible before r14.
        (10903, 1378, 'r14',    'r6',     1),
        (10904, 1378, 'r14',    'r6',     1),
        (10906, 1378, 'r14',    'r6',     1),
        (10907, 1378, 'r14',    'r6',     1),
        (10908, 1378, 'r14',    'r6',     1),
        (11043, 1381, 'Encore', 'R5',    0), -- Be My Friend starts at HDB3; Encore rerates it to HDB2.
        (11050, 1382, 'Encore', 'R5',     1), -- Boogie Land HDB7 is documented in PRO.
        ( 3823,  554, 'v1.09',  'r14',    0), -- Boulafacet Routine debuts at R11 in PRO 2.
        ( 3839,  556, 'r14',    'r6',     1), -- Coalesce HDB8 and Routine 6 were already present before r14.
        ( 3840,  556, 'r14',    'r6',     1),
        (  665,  102, 'r14',    'Initial', 1), -- Chimera: the regular slots were already in PRO.
        (  667,  102, 'r14',    'Initial', 1),
        (  669,  102, 'r14',    'Initial', 1),
        ( 3548,  102, 'r14',    'Initial', 1),
        (  671,  102, 'r14',    'Initial', 1),
        (10951,  102, 'r6',     'Initial', 1),
        (10952,  102, 'r14',    'R5',      1),
        ( 3256,   72, 'v1.09',  'v1.07',  1), -- Deja Vu HDB14.
        ( 3026,  486, 'v1.09',  'v1.05',  1), -- Devil's Spirit D6.
        ( 3873,  560, 'r14',    'r6',     1), -- Electrock Half-Double debuted with the song.
        (11058, 1383, 'Encore', 'R5',     1), -- Destiny Half-Double.
        (11065, 1384, 'Encore', 'R5',     1), -- DJ Superstar Half-Double and Routine.
        (11066, 1384, 'r14',    'r6',     1),
        (11073, 1385, 'Encore', 'R5',     1), -- Do What You Wanna Do Half-Double.
        ( 3047,  214, 'v1.09',  'v1.05',  1), -- Elise's D6 and D15 are visible in v1.05.
        ( 3046,  214, 'v1.09',  'v1.05',  1),
        (11080, 1386, 'Encore', 'R5',     1), -- Exotica Half-Double.
        ( 3668,  545, 'v1.03',  'v1.05',  1), -- Hasse Mich D19.
        ( 3066,  493, 'v1.09',  'v1.05',  1), -- Extravaganza Reborn D10.
        ( 3902,  563, 'r14',    'r6',     1), -- Hardkore Atomic Half-Double and Routine.
        ( 3903,  563, 'r14',    'r6',     1),
        ( 2574,  358, 'v1.09',  'v1.03',  1), -- Hot Issue D26 and two-player Routine.
        ( 3588,  358, 'v1.07',  'v1.05',  1),
        ( 3561,  405, 'v1.09',  'v1.06',  1), -- Guitar Man Practice S1.
        ( 3145,   16, 'Encore', 'R5',     1), -- Hypnosis HDB8.
        ( 3146,   16, 'v1.09',  'v1.03',  1), -- Hypnosis S18.
        ( 3591,  192, 'v1.07',  'v1.05',  1), -- Jonathan's Dream R11.
        (10883, 1375, 'Encore', 'R5',     1), -- July Half-Double.
        (10887, 1375, 'r14',    'r6',     0), -- July: the Crazy replacement dates to r6.
        (10888, 1375, 'r14',    'r6',     1),
        (11101, 1389, 'Encore', 'R5',     1), -- It's Over Now Half-Double.
        (11108, 1390, 'Encore', 'R5',     1), -- Moonstone HDB5.
        ( 3157,    7, 'r14',    'r6',     1), -- Mr. Larpus: R12 predates r14; Infinity keeps its R16.
        ( 3158,    7, 'v1.09',  'v1.03',  1), -- Four-player Routine was already in v1.03.
        (11144, 1395, 'Encore', 'R5',     1), -- Nightmoves HDB4.
        ( 4267,  600, 'v1.09',  'v1.03',  1), -- Nervous Full was unlockable in v1.03.
        ( 4269,  600, 'v1.09',  'v1.03',  1),
        ( 4270,  600, 'v1.09',  'v1.03',  0), -- Keep the D22 rerate in v1.09.
        ( 4272,  601, 'v1.07',  'v1.06',  1), -- Pop The Track Full Routine.
        ( 3596,  189, 'v1.09',  'v1.05',  1), -- Pavane Quest World.
        (11204, 1404, 'Encore', 'R5',     1), -- Radius Half-Double.
        ( 3521,   65, 'r14',    'r6',     1), -- Monkey Fingers keeps its Infinity R21.
        (10817, 1251, 'v1.03',  'r6',     0), -- Everybody's ordinary charts leave with the song.
        (10278, 1251, 'v1.03',  'r6',     0),
        (10276, 1251, 'v1.03',  'r6',     0),
        (10273, 1251, 'v1.03',  'r6',     0),
        (10275, 1251, 'v1.03',  'r6',     0),
        (10818, 1251, 'v1.03',  'r6',     0),
        (11238, 1409, 'Encore', 'R5',     1), -- Ra Half-Double.
        ( 1224,  210, 'v1.03',  'v1.06',  1), -- Pop The Track arcade slots appeared in v1.06.
        ( 1226,  210, 'v1.03',  'v1.06',  1),
        ( 1228,  210, 'v1.03',  'v1.06',  1),
        ( 1229,  210, 'v1.03',  'v1.06',  1),
        ( 3992,  270, 'r14',    'r6',     1), -- Rippin' It Up Easy and Infinity S9.
        ( 1581,  270, 'v1.09',  'v1.03',  1),
        ( 3733,  274, 'v1.09',  'v1.05',  1), -- RE-RAVE four-player Routine.
        ( 4000,  266, 'r14',    'r6',     1), -- Rockhill Normal and six earlier crossovers.
        ( 1555,  266, 'v1.09',  'v1.05',  1),
        ( 1556,  266, 'v1.09',  'v1.05',  1),
        ( 1557,  266, 'v1.09',  'v1.05',  1),
        ( 1558,  266, 'v1.09',  'v1.05',  1),
        ( 1553,  266, 'v1.09',  'v1.05',  1),
        ( 1554,  266, 'v1.09',  'v1.05',  1),
        (11361, 1427, 'Encore', 'R5',     1), -- Round and Round Half-Double.
        ( 3159,   18, 'v1.07',  'v1.06',  1), -- Run to you Routine.
        (11347, 1425, 'Encore', 'R5',     1), -- Robotix Half-Double.
        (  394,   57, 'r14',    'Initial',1), -- Solitary 2's five regular PRO patterns.
        (  391,   57, 'r14',    'Initial',1),
        (  393,   57, 'r14',    'Initial',1),
        (  395,   57, 'r14',    'Initial',1),
        (  389,   57, 'r14',    'Initial',1),
        (10939,   57, 'Encore', 'R5',     1),
        (10838,  204, 'r12',    'r6',     1), -- Smells Like A Chocolate Arcade Easy.
        (11299, 1418, 'Encore', 'R5',     1), -- Riders, Unite! Half-Double.
        ( 1643,  280, 'v1.09',  'v1.03',  1), -- Star Command's three early Infinity crossovers.
        ( 1644,  280, 'v1.09',  'v1.03',  1),
        ( 1645,  280, 'v1.09',  'v1.03',  1),
        ( 3748,  551, 'v1.07',  'v1.05',  1), -- Stop! & Go Routine.
        ( 4044,  267, 'r14',    'r6',     1), -- Switchback Routine keeps R17 in Infinity.
        ( 5175,  704, 'Encore', 'R5',     1), -- Summer (Speedy Mix) Half-Double.
        ( 3978,  207, 'r14',    'r6',     1), -- Rave Until The Night Is Over Routine.
        (11375, 1429, 'Encore', 'R5',     1), -- Take My Time Half-Double.
        ( 3650,  543, 'Encore', 'R5',     1), -- Esperanza keeps its Infinity HDB9.
        ( 3221,   36, 'v1.09',  'v1.03',  0), -- Till the end of time retains D13 in v1.09.
        ( 3895,  562, 'r14',    'r6',     1), -- GO! (EK Mix) Half-Double.
        ( 1576,  269, 'v1.09',  'v1.03',  1), -- Hardkore of the North crossovers and unlockable Half-Double.
        ( 1577,  269, 'v1.09',  'v1.03',  1),
        ( 3908,  269, 'v1.09',  'v1.03',  1),
        (11088, 1388, 'r6',     'Initial',1), -- Infection's PRO debuts.
        (11089, 1388, 'r6',     'Initial',1),
        (11090, 1388, 'r6',     'Initial',1),
        (11091, 1388, 'r6',     'Initial',1),
        (11092, 1388, 'r6',     'Initial',1),
        (11093, 1388, 'r6',     'Initial',1),
        (11094, 1388, 'r6',     'R5',     1),
        ( 3749,  273, 'Encore', 'Initial',1), -- Take Me Back's PRO debuts.
        ( 3750,  273, 'Encore', 'Initial',1),
        ( 3751,  273, 'Encore', 'Initial',1),
        ( 3752,  273, 'Encore', 'Initial',1),
        ( 3753,  273, 'Encore', 'Initial',1),
        ( 3755,  273, 'Encore', 'R5',     1),
        ( 3643,  128, 'Encore', 'R5',     1), -- Energizer Half-Double.
        (  819,  131, 'v1.05',  'v1.03',  1), -- U Got 2 Know's nine baseline Infinity charts.
        (  820,  131, 'v1.05',  'v1.03',  1),
        (  821,  131, 'v1.05',  'v1.03',  1),
        (  822,  131, 'v1.05',  'v1.03',  1),
        (  823,  131, 'v1.05',  'v1.03',  1),
        (  824,  131, 'v1.05',  'v1.03',  1),
        (  825,  131, 'v1.05',  'v1.03',  1),
        (  826,  131, 'v1.05',  'v1.03',  1),
        (  827,  131, 'v1.05',  'v1.03',  1),
        ( 3578,  164, 'v1.09',  'v1.07',  1), -- Tepris's three earlier Infinity slots.
        ( 3579,  164, 'v1.09',  'v1.07',  1),
        (  963,  164, 'v1.09',  'v1.07',  1),
        (11004, 1176, 'r6',     'R5',     0), -- Retire the original Easy when its replacement debuts.
        ( 4066,  271, 'r14',    'r6',     1), -- Tribe Attacker's Routine and early Infinity charts.
        ( 4059,  271, 'v1.09',  'v1.03',  1),
        ( 1588,  271, 'v1.09',  'v1.03',  1),
        ( 1589,  271, 'v1.09',  'v1.03',  1),
        ( 3530,   77, 'v1.05',  'v1.03',  1), -- What Do You Really Want?'s Infinity slots.
        ( 3527,   77, 'v1.09',  'v1.03',  1),
        (  505,   77, 'v1.09',  'v1.03',  1),
        ( 3529,   77, 'v1.09',  'v1.03',  1),
        (  506,   77, 'v1.09',  'v1.03',  1),
        (  507,   77, 'v1.09',  'v1.03',  1),
        ( 3531,   77, 'v1.09',  'v1.03',  1),
        (  508,   77, 'v1.09',  'v1.03',  1),
        (  509,   77, 'v1.09',  'v1.03',  1),
        (11454, 1359, 'r6',     'r12',    1), -- Move the old Oasis debut when upgrading an earlier 22.
        ( 1179,  203, 'v1.09',  'v1.03',  1), -- X-Rave's eight crossovers.
        ( 1180,  203, 'v1.09',  'v1.03',  1),
        ( 1181,  203, 'v1.09',  'v1.03',  1),
        ( 1182,  203, 'v1.09',  'v1.03',  1),
        ( 1183,  203, 'v1.09',  'v1.03',  1),
        ( 1184,  203, 'v1.09',  'v1.03',  1),
        ( 1185,  203, 'v1.09',  'v1.03',  1),
        ( 1186,  203, 'v1.09',  'v1.03',  1),
        ( 4088,  203, 'v1.07',  'v1.05',  1),
        (  235,   35, 'v1.03',  'R5',     0), -- Will-O-The-Wisp keeps the Infinity D10 rerate.
        ( 3758,  272, 'Encore', 'R5',     1), -- Virtual Emotion Half-Double.
        (10859, 1368, 'r14',    'r6',     1), -- Unlikely Routine.
        (  229,   34, 'v1.09',  'v1.05',  1), -- Winter's earlier crossovers.
        (  233,   34, 'v1.09',  'v1.05',  1),
        ( 3773,  278, 'Encore', 'R5',     1), -- Xuxa Half-Double and Routine.
        ( 3780,  278, 'r14',    'r6',     1),
        ( 4073,  578, 'r14',    'v1.09',  1), -- We Are Loud's two late charts.
        ( 4074,  578, 'r14',    'v1.09',  1),
        ( 2446,  424, 'r14',    'Initial',1), -- We Goin' Fly Remix was already in PRO.
        ( 2447,  424, 'r14',    'Initial',1),
        ( 2448,  424, 'r14',    'Initial',1),
        ( 2449,  424, 'r14',    'Initial',1),
        ( 2450,  424, 'r14',    'Initial',1),
        ( 3859,  559, 'v1.09', 'v1.03', 1), -- Dawgs In Da House returns at R14.
        ( 3881,  561, 'r14',   'r6',    1), -- Eternus Routine debuted with the song.
        ( 1160,  201, 'v1.09', 'v1.03', 1), -- Gargoyle Arcade's eight early Infinity crossovers.
        ( 1161,  201, 'v1.09', 'v1.03', 1),
        ( 1162,  201, 'v1.09', 'v1.03', 1),
        ( 1163,  201, 'v1.09', 'v1.03', 1),
        ( 1165,  201, 'v1.09', 'v1.03', 1),
        ( 1166,  201, 'v1.09', 'v1.03', 1),
        ( 1167,  201, 'v1.09', 'v1.03', 1),
        ( 1168,  201, 'v1.09', 'v1.03', 1),
        ( 3886,  201, 'r14',   'r6',    1), -- Gargoyle Half-Double and Routine predate r14.
        ( 3887,  201, 'r14',   'r6',    1),
        (11008, 1180, 'r6',    'R5',    0), -- Retire the original Easy when its replacement debuts.
        ( 3675,  275, 'Encore','R5',    1), -- Heel and Toe Half-Double.
        (  101,   15, 'v1.03', 'r6',    0), -- Ignition Starts leaves with the song; the v1.10 returns stay.
        (  102,   15, 'v1.03', 'r6',    0),
        (  103,   15, 'v1.03', 'r6',    0),
        ( 5017,   15, 'v1.03', 'r6',    0),
        ( 5018,   15, 'v1.03', 'r6',    0),
        ( 5020,   15, 'v1.03', 'r6',    0),
        ( 5023,   15, 'v1.03', 'r6',    0),
        (10875, 1374, 'Encore','R5',    1), -- Incognito Half-Double and separate Crazy/Nightmare replacements.
        (10880, 1374, 'r14',   'r6',    0),
        (10879, 1374, 'r14',   'r6',    1),
        (10874, 1374, 'v1.03', 'r6',    0),
        ( 3955,  205, 'r14',   'r6',    1), -- Necromancy Half-Double and eight Infinity crossovers.
        ( 1195,  205, 'v1.09', 'v1.03', 1),
        ( 1196,  205, 'v1.09', 'v1.03', 1),
        ( 1197,  205, 'v1.09', 'v1.03', 1),
        ( 1198,  205, 'v1.09', 'v1.03', 1),
        ( 1199,  205, 'v1.09', 'v1.03', 1),
        ( 1200,  205, 'v1.09', 'v1.03', 1),
        ( 1201,  205, 'v1.09', 'v1.03', 1),
        ( 1202,  205, 'v1.09', 'v1.03', 1),
        ( 3968,  276, 'r14',   'r6',    1), -- Rainspark Half-Double.
        ( 4081,  200, 'r14',   'r6',    1), -- What Happened Half-Double and seven Infinity crossovers.
        ( 1153,  200, 'v1.09', 'v1.03', 1),
        ( 1154,  200, 'v1.09', 'v1.03', 1),
        ( 1155,  200, 'v1.09', 'v1.03', 1),
        ( 1156,  200, 'v1.09', 'v1.03', 1),
        ( 1157,  200, 'v1.09', 'v1.03', 1),
        ( 1158,  200, 'v1.09', 'v1.03', 1),
        ( 1159,  200, 'v1.09', 'v1.03', 1),
        (   21,    4, 'r6',    'r12',   1), -- Move the Party stage from earlier copies of 22.
        ( 3969,  276, 'v1.03', 'v1.06', 1), -- Move the unlockable debuts from earlier copies of 22.
        ( 3971,  276, 'v1.03', 'v1.06', 1),
        (10800,  277, 'Encore','R5',    1), -- Utopia Arcade Half-Double.
        ( 3764,  209, 'r14',   'r6',    1), -- VVV's two distinct PRO 2 replacements.
        ( 3765,  209, 'r14',   'r6',    1),
        (11383, 1430, 'Encore','R5',    1), -- Who Half-Double.
        (11390, 1431, 'Encore','R5',    1)  -- Zodiac Arcade Half-Double.
)
SELECT c.chartId, old.versionId AS oldVersionId, new.versionId AS newVersionId, x.moveRating
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN _audit22_version old ON old.patch = x.oldPatch
JOIN _audit22_version new ON new.patch = x.newPatch;

-- Earlier rerates: move only the rating; the source takes precedence on conflict.
CREATE TEMP VIEW _audit22_rating_move AS
WITH fixes(chartId, songId, oldPatch, newPatch) AS (
    VALUES
        (3811, 279, 'v1.09', 'v1.03'), -- Be Alive: S4, S7, S14, D9, D14 and R6 predate v1.05.
        (3812, 279, 'v1.09', 'v1.03'),
        (3813, 279, 'v1.09', 'v1.03'),
        (3814, 279, 'v1.09', 'v1.03'),
        (3815, 279, 'v1.09', 'v1.03'),
        (3816, 279, 'v1.09', 'v1.03'),
        (3817, 554, 'v1.09', 'v1.03'), -- Boulafacet: these Infinity ratings were already in v1.03.
        (3818, 554, 'v1.09', 'v1.03'),
        (3819, 554, 'v1.09', 'v1.03'),
        (3821, 554, 'v1.09', 'v1.03'),
        (3823, 554, 'v1.09', 'v1.03'),
        (3824, 554, 'v1.09', 'v1.03'),
        (3830, 555, 'v1.09', 'v1.03'), -- Chaotic White D15 predates v1.09.
        (3841, 557, 'v1.09', 'v1.03'), -- Concerto: all six Infinity ratings were already in v1.03.
        (3842, 557, 'v1.09', 'v1.03'),
        (3843, 557, 'v1.09', 'v1.03'),
        (3844, 557, 'v1.09', 'v1.03'),
        (3845, 557, 'v1.09', 'v1.03'),
        (3846, 557, 'v1.09', 'v1.03'),
        (10780, 1369, 'r6', 'r12'),   -- Closer to Heaven: the existing r12 update dates S7.
        (3853, 559, 'v1.09', 'v1.03'), -- Dawgs In Da House: early Infinity ratings.
        (3854, 559, 'v1.09', 'v1.03'),
        (3855, 559, 'v1.09', 'v1.03'),
        (3856, 559, 'v1.09', 'v1.03'),
        (3857, 559, 'v1.09', 'v1.03'),
        (3858, 559, 'v1.09', 'v1.03'),
        (3622, 541, 'v1.09', 'v1.03'), -- Coming Out Routine 7 was already in v1.03.
        (3010, 489, 'v1.10', 'v1.09'), -- Creatures ov Deception: keep the earlier v1.03 ratings.
        (3009, 489, 'v1.10', 'v1.09'),
        (3863, 208, 'v1.09', 'v1.10'), -- Dream To Nightmare: move S21 to the late snapshot.
        (3901, 563, 'v1.09', 'v1.03'), -- Hardkore Atomic D19 predates v1.09.
        ( 105,  16, 'v1.09', 'v1.03'), -- Hypnosis D15 and HDB11 were present at the return.
        (3145,  16, 'v1.09', 'v1.03'),
        (10084, 1214, 'Encore', 'R5'),  -- Mexi Mexi Normal keeps S3 in Initial.
        ( 3933,  567, 'v1.09', 'v1.10'), -- Maslo Normal only reaches S6 in v1.10.
        ( 3934,  567, 'v1.09', 'v1.03'),
        ( 3935,  567, 'v1.09', 'v1.03'),
        ( 3937,  567, 'v1.09', 'v1.03'),
        (11142, 1395, 'Encore', 'R5'), -- Nightmoves Freestyle keeps D4 in Initial.
        ( 4135,  212, 'v1.09', 'v1.10'), -- Passacaglia keeps R?? through v1.09.
        ( 3992,  270, 'v1.09', 'v1.03'), -- Rippin' It Up's Infinity ratings.
        ( 3993,  270, 'v1.09', 'v1.03'),
        ( 3994,  270, 'v1.09', 'v1.03'),
        ( 3995,  270, 'v1.09', 'v1.03'),
        ( 3996,  270, 'v1.09', 'v1.03'),
        ( 3997,  270, 'v1.09', 'v1.03'),
        ( 3726,  274, 'v1.09', 'v1.05'), -- RE-RAVE's Infinity ratings.
        ( 3727,  274, 'v1.09', 'v1.05'),
        ( 3728,  274, 'v1.09', 'v1.05'),
        ( 3729,  274, 'v1.09', 'v1.05'),
        ( 3730,  274, 'v1.09', 'v1.05'),
        ( 3731,  274, 'v1.09', 'v1.05'),
        ( 3732,  274, 'v1.09', 'v1.05'),
        ( 4004,  266, 'v1.09', 'v1.05'), -- Rockhill D22.
        ( 3737,  550, 'v1.09', 'v1.03'), -- Shooting Star Crazy S11.
        ( 3986,  572, 'v1.09', 'v1.03'), -- Right Back Up's early Infinity ratings.
        ( 3987,  572, 'v1.09', 'v1.03'),
        ( 3988,  572, 'v1.09', 'v1.03'),
        ( 3989,  572, 'v1.09', 'v1.03'),
        ( 3990,  572, 'v1.09', 'v1.03'),
        ( 3991,  572, 'v1.09', 'v1.03'),
        ( 4018,  574, 'v1.09', 'v1.03'), -- Span's early Infinity ratings.
        ( 4019,  574, 'v1.09', 'v1.03'),
        ( 4020,  574, 'v1.09', 'v1.03'),
        ( 4021,  574, 'v1.09', 'v1.03'),
        ( 4022,  574, 'v1.09', 'v1.03'),
        ( 4023,  574, 'v1.09', 'v1.03'),
        ( 3982,  571, 'v1.09', 'v1.07'), -- Rave C.T.M. Crazy S14.
        ( 3649,  543, 'r14',   'Encore'), -- Esperanza keeps D12 before Encore.
        ( 3888,  562, 'v1.09', 'v1.03'), -- Early Infinity ratings for GO! (EK Mix).
        ( 3889,  562, 'v1.09', 'v1.03'),
        ( 3890,  562, 'v1.09', 'v1.03'),
        ( 3891,  562, 'v1.09', 'v1.03'),
        ( 3895,  562, 'v1.09', 'v1.03'),
        ( 3894,  562, 'v1.09', 'v1.05'),
        ( 3904,  269, 'v1.09', 'v1.03'), -- Early Infinity ratings for Hardkore of the North.
        ( 3905,  269, 'v1.09', 'v1.03'),
        ( 3906,  269, 'v1.09', 'v1.03'),
        ( 3907,  269, 'v1.09', 'v1.03'),
        ( 3909,  269, 'v1.09', 'v1.03'),
        ( 3910,  269, 'v1.09', 'v1.03'),
        ( 4211,  588, 'v1.09', 'v1.05'), -- True S18.
        ( 3911,  564, 'v1.09', 'v1.03'), -- Hell Flame's five Infinity rerates.
        ( 3913,  564, 'v1.09', 'v1.03'),
        ( 3914,  564, 'v1.09', 'v1.03'),
        ( 3915,  564, 'v1.09', 'v1.03'),
        ( 3916,  564, 'v1.09', 'v1.03'),
        ( 4060,  271, 'v1.09', 'v1.03'), -- Tribe Attacker keeps the later S8 on #4062.
        ( 4061,  271, 'v1.09', 'v1.03'),
        ( 4063,  271, 'v1.09', 'v1.03'),
        ( 4064,  271, 'v1.09', 'v1.03'),
        ( 4065,  271, 'v1.09', 'v1.03'),
        ( 4066,  271, 'v1.09', 'v1.03'),
        ( 3222,   40, 'v1.09', 'v1.03'), -- Vook keeps HDB9 at the Infinity boundary.
        (  231,   34, 'v1.09', 'v1.05'), -- Winter's earlier Infinity ratings.
        (  232,   34, 'v1.09', 'v1.05'),
        (  234,   34, 'v1.09', 'v1.05'),
        ( 3225,   34, 'v1.09', 'v1.05'),
        ( 3777,  278, 'v1.09', 'v1.03'), -- Xuxa Crazy S15.
        ( 3779,  278, 'r14',   'Encore'), -- Nightmare D11 was already in Encore.
        ( 3874,  561, 'v1.09', 'v1.03'), -- Eternus's eight Infinity rerates.
        ( 3875,  561, 'v1.09', 'v1.03'),
        ( 3876,  561, 'v1.09', 'v1.03'),
        ( 3877,  561, 'v1.09', 'v1.03'),
        ( 3878,  561, 'v1.09', 'v1.03'),
        ( 3879,  561, 'v1.09', 'v1.03'),
        ( 3880,  561, 'v1.09', 'v1.03'),
        ( 3881,  561, 'v1.09', 'v1.03'),
        ( 3882,  201, 'v1.09', 'v1.03'), -- Gargoyle Arcade's early Infinity rerates.
        ( 3883,  201, 'v1.09', 'v1.03'),
        ( 3885,  201, 'v1.09', 'v1.03'),
         ( 3886,  201, 'v1.09', 'v1.03'),
         (10873, 1374, 'r14',   'R5'), -- Incognito keeps D6 in Initial.
         ( 3953,  205, 'v1.09', 'v1.03'), -- Necromancy's three early Infinity rerates.
         ( 3954,  205, 'v1.09', 'v1.03'),
         ( 3955,  205, 'v1.09', 'v1.03'),
         ( 3969,  276, 'v1.09', 'v1.06'), -- Rainspark's unlockable slots.
         ( 3971,  276, 'v1.09', 'v1.06'),
         ( 4080,  200, 'v1.09', 'v1.05'), -- What Happened D21; March 2014 footage.
         (10992,  277, 'r14', 'R5'), -- Utopia's early Easy and Normal ratings stay in Initial.
         (10993,  277, 'r14', 'R5')
)
SELECT c.chartId, old.versionId AS oldVersionId, new.versionId AS newVersionId
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN _audit22_version old ON old.patch = x.oldPatch
JOIN _audit22_version new ON new.patch = x.newPatch;

-- Role corrections can move a label without moving availability or ratings.
CREATE TEMP VIEW _audit22_label_move AS
WITH fixes(chartId, songId, labelTitle, oldPatch, newPatch) AS (
    VALUES
        (731, 114, 'CRAZY',     'v1.09', 'v1.03'), -- Beat # No.4 (Full Song).
        (732, 114, 'NIGHTMARE', 'v1.09', 'v1.03'),
        (733, 114, 'FREESTYLE', 'v1.09', 'v1.03'),
        (4261, 598, 'GAUNTLET', 'v1.03', 'r14'),
        (4273, 602, 'GAUNTLET', 'v1.09', 'r14'),
        (4274, 603, 'GAUNTLET', 'v1.09', 'r12'),
        (3222,  40, 'HALF-DOUBLE', 'v1.09', 'R5'),
        (3225,  34, 'HALF-DOUBLE', 'v1.09', 'R5')
)
SELECT l.chartLabelId, old.versionId AS oldVersionId, new.versionId AS newVersionId
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN chartLabel l USING (chartId) JOIN label n USING (labelId)
JOIN _audit22_version old ON old.patch = x.oldPatch
JOIN _audit22_version new ON new.patch = x.newPatch
WHERE n.internalTitle = x.labelTitle
UNION ALL
SELECT l.chartLabelId, x.oldVersionId, x.newVersionId
FROM _audit22_move x JOIN chartLabel l USING (chartId)
JOIN label n USING (labelId)
-- These labels have their own expiry events, independent of the availability move.
WHERE (n.internalTitle <> 'UNLOCK REQUIRED'
       OR x.chartId NOT IN (4267, 4269, 4270, 3908, 11088, 11089, 11090, 11091, 11092, 11093, 11094))
  AND (x.chartId, n.internalTitle) <> (235, 'HALF-DOUBLE');

-- Missing distinct patterns. A cutoff at Infinity v1.03 masks inheritance
-- from PRO 2; it does not claim the chart was physically removed in v1.03.
-- R14 anchors the course files unless an earlier snapshot is supported.
-- R5 is the modeled Half-Double boundary.
CREATE TEMP TABLE _audit22_new_chart AS
WITH charts(chartId, songId, firstPatch, cutoffPatch, mode, level, stepmaker, role, description, courseLabel) AS (
    VALUES
        (11392,  552, 'r14',   'v1.03', 'S',  12, 'J. FELDS',     'CRAZY',       'From "Cry of the Wolf"',    'GAUNTLET'),
        (11393,  552, 'r14',   'v1.03', 'S',  11, 'J. DREAD',     'CRAZY',       'From "Darkly We Wander 2"', 'GAUNTLET'),
        (11394,  392, 'R5',    'v1.03', 'HDB', 3, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11395,  392, 'r12',   'v1.03', 'S',   9, 'E. STERLING',  'CRAZY',       'From "Vocal Outrage"',      'GAUNTLET'),
        (11396,  202, 'r14',   'v1.03', 'S',  12, 'J. FELDS',     'CRAZY',       'From "Broken Waists"',      'GAUNTLET'),
        (11397,   24, 'R5',    'v1.03', 'HDB', 8, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL,                 NULL),
        (11398,  101, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11399, 1380, 'r14',   'v1.03', 'S',   3, 'J. DREAD',     'HARD',        'From "The First Step"',     'GAUNTLET'),
        (11400, 1256, 'R5',    'r6',    'HDB', 6, 'E. STERLING',  'HALF-DOUBLE', NULL,                 NULL),
        (11402,  110, 'R5',    'v1.03', 'HDB', 8, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11403,   66, 'R5',    'v1.03', 'HDB', 8, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL,                 NULL),
        (11404,  105, 'R5',    'v1.03', 'HDB', 9, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11405,   58, 'R5',    'v1.03', 'HDB',11, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11406,    4, 'R5',    'v1.03', 'HDB', 9, 'J. DREAD',     'HALF-DOUBLE', NULL,                 NULL),
        (11407,    4, 'r6',    'v1.03', 'S',   9, 'J. DREAD',     'CRAZY',       'From "A Different Perspective", stage 3', 'GAUNTLET'),
        (11408, 1373, 'R5',    'v1.03', 'HDB', 2, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11409, 1373, 'r6',    'v1.03', 'S',  10, 'J. DREAD',     'CRAZY',       'From "Don''t Trust Anything"', 'GAUNTLET'),
        (11410, 1257, 'R5',    'r6',    'HDB', 9, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11411,   47, 'Encore','v1.03', 'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11412,   47, 'r12',   'v1.03', 'S',  12, 'E. HOLNIKER', 'CRAZY',       'From "Don''t Fall Off"', 'GAUNTLET'), -- Stage 3.
        (11413,   42, 'R5',    'v1.03', 'HDB',11, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11414,   70, 'R5',    'r6',    'HDB', 8, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11415,  490, 'v1.10', NULL,    'D',  19, 'H. FELKER',   NULL,          NULL, NULL),
        (11416, 1230, 'R5',    'r6',    'HDB', 4, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11417,  556, 'r6',    'v1.03', 'S',   9, 'J. DREAD',     'CRAZY',       'From "Trancemission", stage 1; also from "Getting Technical"', 'GAUNTLET'),
        (11418,  396, 'R5',    'v1.03', 'HDB', 9, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11419, 1367, 'r14',   'v1.03', 'S',   8, 'J. FELDS',     'CRAZY',       'From "Cry of the Wolf", stage 1', 'GAUNTLET'),
        (11420,  102, 'r14',   'v1.03', 'S',   9, 'E. HOLNIKER', 'CRAZY',       'From "Don''t Fall Off", stage 1', 'GAUNTLET'),
        (11421,   76, 'Encore','r6',    'HDB',12, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11422,  103, 'R5',    'v1.03', 'HDB', 4, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11423,  541, 'r6',    'v1.03', 'S',   9, 'J. DREAD',     'CRAZY',       'From "Nonaggression", stage 2', 'GAUNTLET'),
        (11424, 1383, 'r14',   'v1.03', 'S',   8, 'E. HOLNIKER', 'CRAZY',       'From "Digital Love", stage 1', 'GAUNTLET'),
        (11425,  542, 'r12',   'v1.03', 'S',  12, 'E. STERLING',  'CRAZY',       'From "Impenetrable Defenses", stage 1', 'GAUNTLET'),
        (11426, 1392, 'r12',   'v1.03', 'S',   9, 'E. HOLNIKER', 'CRAZY',       'From "Vocal Outrage", stage 3', 'GAUNTLET'),
        (11427,   19, 'R5',    'r6',    'HDB', 8, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11428,   28, 'r6',    'v1.03', 'S',  11, 'J. DREAD',     'CRAZY',       'From "Classical Insanity", stage 3', 'GAUNTLET'),
        (11429,   12, 'R5',    'v1.03', 'HDB',10, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11430,   63, 'R5',    'v1.03', 'HDB',10, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11431,  400, 'R5',    'v1.03', 'HDB', 2, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11432,   23, 'R5',    'v1.03', 'HDB', 3, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11433,  545, 'r12',   'v1.03', 'S',  14, 'J. DREAD',     'CRAZY',       'From "Impenetrable Defenses", stage 3', 'GAUNTLET'),
        (11434,  883, 'R5',    'r6',    'HDB', 2, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11435, 1177, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11436, 1125, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11437, 1175, 'R5',    'r6',    'HDB', 2, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL), -- Go Back: the fan-made D3 copy has no chart ID.
        (11438, 1225, 'R5',    'r6',    'HDB', 2, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11439, 1361, 'r14',   'v1.03', 'S',   9, 'J. DREAD',     'CRAZY',       'From "Darkly We Wander 2", stage 1', 'GAUNTLET'),
        (11440,  544, 'r6',    'v1.03', 'S',  10, 'E. HOLNIKER', 'CRAZY',       'From "Digital Love", stage 2', 'GAUNTLET'),
        (11441,  568, 'r14',   'v1.03', 'S',   4, 'J. DREAD',     'HARD',        'From "The First Step", stage 3', 'GAUNTLET'),
        (11442,   56, 'R5',    'v1.03', 'HDB', 6, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11443,  546, 'r14',   'v1.03', 'S',  12, 'J. DREAD',     'CRAZY',       'From "Stamina Tester", stage 2', 'GAUNTLET'),
        (11444, 1218, 'R5',    'r6',    'HDB', 6, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11445, 1178, 'R5',    'r6',    'HDB', 3, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11446, 1182, 'R5',    'r6',    'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11447,   64, 'R5',    'v1.03', 'HDB', 4, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11448,   65, 'R5',    'v1.03', 'HDB', 9, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11449,    7, 'R5',    'v1.03', 'HDB', 9, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11450,   48, 'R5',    'v1.03', 'HDB',10, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11451,   48, 'r6',    'v1.03', 'S',   3, 'J. DREAD',     NULL,          'From "Don''t Trust Anything", stage 1', 'GAUNTLET'),
        (11452,   48, 'r14',   'v1.03', 'S',  14, 'J. DREAD',     'CRAZY',       'From "Dread Reckoning", stage 4', 'GAUNTLET'),
        (11453, 1359, 'R5',    'v1.03', 'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11454, 1359, 'r12',   'v1.03', 'S',  10, 'J. FELDS',     'CRAZY',       'From "Flashback", stage 3', 'GAUNTLET'),
        (11455, 1359, 'r14',   'v1.03', 'S',  11, 'J. DREAD',     'CRAZY',       'From "Darkly We Wander 2", stage 3', 'GAUNTLET'),
        (11456,  498, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11457,    9, 'R5',    'v1.03', 'HDB', 6, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11458, 1404, 'r6',    'v1.03', 'S',  11, 'N. PSYHOGIOS', 'CRAZY',       'From "Don''t Trust Anything", stage 3', 'GAUNTLET'),
        (11459,  569, 'r6',    'v1.03', 'S',  10, 'J. DREAD',     'CRAZY',       'From "Trancemission", stage 2', 'GAUNTLET'),
        (11460, 1407, 'r6',    'v1.03', 'S',  10, 'J. DREAD',     NULL,          'From "Trancemission", stage 4', 'GAUNTLET'),
        (11461, 1362, 'r14',   'v1.03', 'S',   9, 'J. FELDS',     'CRAZY',       'From "Cry of the Wolf", stage 2', 'GAUNTLET'),
        (11462,  548, 'r14',   'v1.03', 'S',  11, 'E. HOLNIKER', 'CRAZY',       'From "Digital Love", stage 3', 'GAUNTLET'),
        (11463,   53, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11464,   50, 'R5',    'v1.03', 'HDB',13, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11465,  435, 'r14',   'v1.03', 'S',  10, 'J. FELDS',     'CRAZY',       'From "Cry of the Wolf", stage 3', 'GAUNTLET'),
        (11466,  435, 'r12',   'v1.03', 'S',  11, 'N. PSYHOGIOS', 'CRAZY',       'From "Wrath of WinDEU", stage 1', 'GAUNTLET'),
        (11467,  264, 'r14',   'v1.03', 'S',  12, 'J. DREAD',     'CRAZY',       'From "Stamina Tester", stage 3', 'GAUNTLET'),
        (11468,   39, 'R5',    'v1.03', 'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11469,   39, 'r14',   'v1.03', 'S',   9, NULL,           'CRAZY',       'From "Something Familiar", stage 1', 'GAUNTLET'),
        (11470,   13, 'R5',    'v1.03', 'HDB',11, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11471,   13, 'r12',   'v1.03', 'S',  13, 'E. HOLNIKER', 'CRAZY',       'From "Don''t Fall Off", stage 4', 'GAUNTLET'),
        (11472,    8, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11473,    8, 'r12',   'v1.03', 'S',  10, 'E. HOLNIKER', 'CRAZY',       'From "Don''t Fall Off", stage 2', 'GAUNTLET'),
        (11474,   43, 'R5',    'v1.03', 'HDB',10, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11475, 1387, 'r12',   'v1.03', 'S',   5, 'J. FELDS',     'HARD',        'From "Easing In To It", stage 3', 'GAUNTLET'),
        (11476, 1410, 'r14',   'v1.03', 'S',   2, 'J. DREAD',     NULL,          'From "The First Step", stage 1', 'GAUNTLET'),
        (11477,  763, 'r12',   'v1.03', 'S',  10, 'J. DREAD',     'CRAZY',       'From "Broken Waists", stage 4', 'GAUNTLET'),
        (11478,  549, 'r14',   'v1.03', 'S',  10, 'J. DREAD',     'CRAZY',       'From "Something Familiar", stage 3', 'GAUNTLET'),
        (11479,  427, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11480,   51, 'R5',    'v1.03', 'HDB',12, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11481,   51, 'r12',   'v1.03', 'S',   9, 'J. DAVIS',     NULL,          'From "Watch Your Step", stage 3', 'GAUNTLET'),
        (11482, 1402, 'r12',   'v1.03', 'S',  10, 'S. HANSON',    'CRAZY',       'From "Vocal Outrage", stage 2', 'GAUNTLET'),
        (11483,  274, 'r12',   'v1.03', 'S',  11, 'N. PSYHOGIOS', 'CRAZY',       'From "Wrath of WinDEU", stage 2', 'GAUNTLET'),
        (11484, 1427, 'r6',    'v1.03', 'S',   9, 'J. DREAD',     'CRAZY',       'From "A Different Perspective", stage 4', 'GAUNTLET'),
        (11485,   52, 'R5',    'v1.03', 'HDB', 7, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11486,   67, 'R5',    'v1.03', 'HDB',11, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11487,   67, 'r6',    'v1.03', 'S',  13, 'J. DREAD',     'CRAZY',       'From "Classical Insanity", stage 4', 'GAUNTLET'),
        (11488,  892, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11489, 1425, 'r6',    'v1.03', 'S',  11, NULL,           'CRAZY',       'From "The Trinity", stage 3; course only, alternate audio edit (transition extended by 4.4 seconds).', 'GAUNTLET'),
        (11490,    5, 'R5',    'v1.03', 'HDB', 9, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11491, 1183, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11492,   17, 'R5',    'v1.03', 'HDB',10, 'N. PSYHOGIOS', 'HALF-DOUBLE', NULL, NULL),
        (11493, 1261, 'R5',    'r6',    'HDB', 4, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11494,   57, 'r14',   'v1.03', 'S',  13, 'J. DREAD',     'CRAZY',       'From "Something Familiar", stage 4', 'GAUNTLET'),
        (11495, 1418, 'r14',   'v1.03', 'S',  11, 'J. DREAD',     'CRAZY',       'From "Stamina Tester", stage 1', 'GAUNTLET'),
        (11496,  140, 'v1.06', NULL,    'R',  16, 'ANDAMIRO',     'TWO PLAYERS', NULL, NULL), -- QC018 has no separate chart ID in the source.
        (11497,   45, 'R5',    'r6',    'HDB', 5, 'J. DREAD',     'HALF-DOUBLE', NULL, NULL),
        (11498,  551, 'r6',    'v1.03', 'S',  13, 'E. STERLING', 'CRAZY',       'From "Don''t Trust Anything", stage 4', 'GAUNTLET'),
        (11499, 1415, 'r6',    'v1.03', 'S',  11, 'J. DREAD',    'CRAZY',       'From "Trancemission", stage 3', 'GAUNTLET'),
        (11500,  428, 'R5',    'v1.03', 'HDB', 2, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11501,  426, 'R5',    'v1.03', 'HDB', 5, 'E. STERLING', 'HALF-DOUBLE', NULL, NULL),
        (11502,   69, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11503,   69, 'r6',    'v1.03', 'S',  10, 'J. DREAD',    'CRAZY',       'From "Classical Insanity", stage 1', 'GAUNTLET'),
        (11504, 1184, 'R5',    'r6',    'HDB', 7, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11505,   71, 'R5',    'v1.03', 'HDB', 4, 'E. STERLING', 'HALF-DOUBLE', NULL, NULL),
        (11506, 1181, 'R5',    'r6',    'HDB', 9, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11507,  207, 'r14',   'v1.03', 'S',  10, 'K. PROCTOR',  'CRAZY',       'From "Just Like a Cat", stage 1', 'GAUNTLET'),
        (11508,   30, 'R5',    'v1.03', 'HDB', 8, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11509,   30, 'r14',   'v1.03', 'S',  10, 'J. DREAD',    'CRAZY',       'From "Just Like a Cat", stage 2', 'GAUNTLET'),
        (11510,   30, 'v1.10', NULL,    'R',  14, 'ANDAMIRO',    'TWO PLAYERS', 'QC405 pattern.', NULL),
        (11511, 1429, 'r12',   'v1.03', 'S',   8, 'J. DREAD',    'CRAZY',       'From "Broken Waists", stage 1', 'GAUNTLET'),
        (11512, 1419, 'r14',   'v1.03', 'S',   5, 'J. DREAD',    NULL,          'From "The First Step", stage 4', 'GAUNTLET'),
        (11513,  543, 'r6',    'v1.03', 'S',   9, NULL,          'CRAZY',       'From "The Trinity", stage 2', 'GAUNTLET'),
        (11514,  404, 'R5',    'v1.03', 'HDB', 7, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11515,  404, 'r12',   'v1.03', 'S',   9, 'J. DREAD',    'CRAZY',       'From "Watch Your Step", stage 4; also from "Afraid of Change"', 'GAUNTLET'),
        (11516,  126, 'R5',    'v1.03', 'HDB', 5, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11517,  126, 'r12',   'v1.03', 'S',  10, 'J. DREAD',    'CRAZY',       'From "Watch Your Step"', 'GAUNTLET'),
        (11518, 1179, 'R5',    'r6',    'HDB', 3, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11519,   91, 'v1.10', NULL,   'R',  20, 'ANDAMIRO',    'TWO PLAYERS', 'QC403 pattern.', NULL),
        (11520,   74, 'R5',    'v1.03', 'HDB', 6, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11521,  104, 'R5',    'v1.03', 'HDB', 8, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11522, 1388, 'r14',   'v1.03', 'S',  10, 'J. DREAD',    'CRAZY', 'From "Something Familiar", stage 2', 'GAUNTLET'),
        (11523, 1388, 'r12',   'v1.03', 'S',  12, 'J. DREAD',    'CRAZY', 'From "Dread Reckoning", stage 3', 'GAUNTLET'),
        (11524,  273, 'r14',   'v1.03', 'S',  11, 'N. PSYHOGIOS','CRAZY', 'From "Darkly We Wander 2", stage 2', 'GAUNTLET'),
        (11525,  273, 'r14',   'v1.03', 'S',  10, 'E. HOLNIKER', 'CRAZY', 'From "Digital Love", stage 4', 'GAUNTLET'),
        (11526,  273, 'r12',   'v1.03', 'S',  11, 'J. DREAD',    'CRAZY', 'From "Dread Reckoning", stage 2', 'GAUNTLET'),
        (11527, 1428, 'r12',   'v1.03', 'S',  10, 'J. DREAD',    'CRAZY', 'From "Dread Reckoning", stage 1', 'GAUNTLET'),
        (11528,  128, 'r12',   'v1.03', 'S',  11, 'J. FELDS',    'CRAZY', 'From "Flashback", stage 4', 'GAUNTLET'),
        (11529, 1424, 'r12',   'v1.03', 'S',   9, 'J. FELDS',    'CRAZY', 'From "Flashback", stage 2', 'GAUNTLET'),
        (11530, 1421, 'r12',   'v1.03', 'S',   9, 'J. FELDS',    'CRAZY', 'From "Flashback", stage 1', 'GAUNTLET'),
        (11531,  453, 'v1.03', 'v1.05', 'S',  19, 'KahruNYA',   NULL,          NULL, NULL),
        (11532, 1163, 'R5',    'r6',    'HDB', 5, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11533, 1176, 'R5',    'r6',    'S',   1, 'K. WARD',     'EASY',        NULL, NULL),
        (11534, 1176, 'R5',    'r6',    'HDB',11, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11535,  107, 'R5',    'v1.03', 'HDB', 2, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11536,  107, 'r12',   'v1.03', 'S',  12, 'J. DREAD',    'CRAZY',       'From "Heavy Metal", stage 1', 'GAUNTLET'),
        (11537,  564, 'r12',   'v1.03', 'S',  13, 'J. DREAD',    'CRAZY',       'From "Heavy Metal", stage 2', 'GAUNTLET'),
        (11538,   10, 'v1.10', NULL,    'R',  13, 'ANDAMIRO',    'TWO PLAYERS', 'From "Mirror".', NULL),
        (11539,   10, 'r6',    'v1.03', 'S',  11, 'J. DREAD',    'CRAZY',       'From "Classical Insanity", stage 2', 'GAUNTLET'),
        (11540,  109, 'R5',    'v1.03', 'HDB', 9, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11541,   35, 'r12',   'v1.03', 'S',  12, 'N. PSYHOGIOS','CRAZY',       'From "Wrath of WinDEU", stage 4', 'GAUNTLET'),
        (11542,  272, 'r12',   'v1.03', 'S',  12, 'N. PSYHOGIOS','CRAZY',       'From "Wrath of WinDEU", stage 3', 'GAUNTLET'),
        (11543,  100, 'R5',    'v1.03', 'HDB', 9, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11544,   68, 'R5',    'v1.03', 'HDB',13, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11545,   68, 'r12',   'v1.03', 'S',  11, 'J. DAVIS',    'CRAZY',       'From "Vocal Outrage", stage 4', 'GAUNTLET'),
        (11546,   49, 'Initial','v1.03','D',   9, 'J. DREAD',    'FREESTYLE',   NULL, NULL),
        (11547,   49, 'R5',    'v1.03', 'HDB', 8, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11548,   49, 'r12',   'v1.03', 'S',  10, 'J. DREAD',    NULL,          'From "Broken Waists", stage 2', 'GAUNTLET'),
        (11549,   59, 'R5',    'v1.03', 'HDB', 9, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11550,  561, 'r6',    'v1.03', 'S',   9, 'E. HOLNIKER', 'CRAZY',       'From "Nonaggression", stage 1', 'GAUNTLET'),
        (11551,  201, 'r6',    'v1.03', 'S',   8, 'J. DREAD',    'CRAZY',       'From "Nonaggression", stage 3', 'GAUNTLET'),
        (11552,  406, 'R5',    'r6',    'HDB', 4, 'J. DREAD',    'HALF-DOUBLE', NULL, NULL),
        (11553, 1180, 'R5',    'r6',    'S',   1, 'K. WARD',     'EASY',        NULL, NULL),
        (11554, 1180, 'R5',    'r6',    'HDB', 8, 'N. PSYHOGIOS','HALF-DOUBLE', NULL, NULL),
        (11555,  275, 'r12',   'v1.03', 'S',   5, 'J. FELDS',    NULL,         'From "Easing In To It", stage 2', 'GAUNTLET'),
        (11556, 1374, 'r6',    'v1.03', 'D',  12, 'J. DREAD',    'NIGHTMARE',  NULL, NULL),
        (11557, 1374, 'r6',    'v1.03', 'S',   8, 'J. FELDS',    'CRAZY',      'From "A Different Perspective", stage 2', 'GAUNTLET'),
        (11558,  200, 'r14',   'v1.03', 'S',  13, 'S. HANSON',   'CRAZY',      'From "Impenetrable Defenses", stage 2', 'GAUNTLET'),
        (11559,   29, 'r12',   'v1.03', 'S',   8, 'E. STERLING', 'CRAZY',      'From "Watch Your Step", stage 1', 'GAUNTLET'),
        (11560, 1431, 'r6',    'v1.03', 'S',   9, NULL,          'CRAZY',      'From "The Trinity", stage 1; course only, alternate audio edit (16 extra beats in the middle).', 'GAUNTLET'),
        (11561,  277, 'r6',    'v1.03', 'S',  11, NULL,          'CRAZY',      'From "The Trinity", stage 4; course only, alternate audio edit (32 extra beats).', 'GAUNTLET')
)
SELECT x.chartId, x.songId, start.versionId, stop.versionId AS cutoffVersionId,
       x.mode, x.level, x.stepmaker, x.role, x.description, x.courseLabel,
        -- Cranky Mix already allocated IDs with order 11440 before these two charts were added.
        CASE WHEN x.chartId = 11439 THEN 11440 ELSE x.chartId END AS allocationOrder
FROM charts x JOIN song s USING (songId)
JOIN _audit22_version start ON start.patch = x.firstPatch
LEFT JOIN _audit22_version stop ON stop.patch = x.cutoffPatch;

-- Missing availability events for existing patterns.
CREATE TEMP VIEW _audit22_chart_appearance AS
WITH appearances(chartId, songId, patch, cutoffPatch, operation, mode, level, role, allocationOrder, description, redundantCrossPatch) AS (
    -- Allegro S22 matches EXC's chart. The v1.09 menu has seven singles;
    -- the S22 footage shows it as an eighth. Fiesta 2 v1.60 predates
    -- Infinity v1.10 in release dates despite the catalog sort order.
    -- https://www.youtube.com/watch?v=DUmMP57QriU&t=1620s
    -- https://www.youtube.com/watch?v=z2SFflZ6UGY&t=10s
    VALUES
        ( 1178,  202, 'v1.10', NULL, 'CROSS', 'S',  22, NULL,          NULL,  NULL, NULL),
        ( 1252,  213, 'v1.10', NULL, 'CROSS', 'D',  20, NULL,          NULL,  NULL, NULL), -- Baroque Virus; same pattern as Fiesta 2.
        (10257, 1248, 'R5',    'r6', 'CROSS', 'HDB', 5, 'HALF-DOUBLE', NULL,  NULL, NULL), -- Bambole leaves with the song.
        ( 1638,  279, 'v1.10', NULL, 'CROSS', 'S',  15, NULL,          NULL,  NULL, NULL), -- Be Alive: five Fiesta 2 patterns.
        ( 1639,  279, 'v1.10', NULL, 'CROSS', 'S',  17, NULL,          NULL,  NULL, NULL),
        ( 1640,  279, 'v1.10', NULL, 'CROSS', 'D',  10, NULL,          NULL,  NULL, NULL),
        ( 1641,  279, 'v1.10', NULL, 'CROSS', 'D',  16, NULL,          NULL,  NULL, NULL),
        ( 1642,  279, 'v1.10', NULL, 'CROSS', 'R',  17, 'TWO PLAYERS', 11404, NULL, NULL), -- Allocate after prior batches.
        (   21,    4, 'r12',   NULL, 'CROSS', 'S',  11, 'CRAZY',       11406, 'From "Party", stage 2', 'v1.03'),
        (  292,   42, 'v1.10', NULL,    'CROSS', 'S', 17, NULL,    NULL,  NULL, NULL), -- Chicken Wing; same pattern as Fiesta 2.
        ( 2314,  396, 'r12',   'v1.03', 'CROSS', 'S', 10, 'CRAZY', 11418, 'From "Pop Style", stage 3', NULL),
        (10380, 1210, 'R5',    'r6',    'CROSS', 'HDB', 6, 'HALF-DOUBLE', 11420, NULL, NULL), -- Clap Your Hands.
        ( 6462,   27, 'Encore','v1.03', 'CROSS', 'HDB', 6, 'HALF-DOUBLE', 11420, NULL, NULL), -- Come to Me (BanYa).
        ( 3190,   41, 'R5',    'v1.03', 'CROSS', 'HDB', 7, 'HALF-DOUBLE', NULL, NULL, NULL), -- Preserve the Infinity v1.09 boundary.
        (10713,   41, 'v1.03', NULL,    'DELETE', NULL, NULL, NULL,      NULL, NULL, NULL),
        ( 5013,  431, 'R5',    'v1.03', 'CROSS', 'HDB', 7, 'HALF-DOUBLE', NULL, NULL, NULL), -- D Gang returns at HDB6.
        ( 2484,  431, 'r12',   'v1.03', 'CROSS', 'S',  12, 'CRAZY',     11444, 'From "Party", stage 4', NULL),
        ( 1233,  211, 'v1.10', NULL,    'CROSS', 'S',   4, NULL, NULL, NULL, NULL), -- Electric Arcade: Fiesta 2 patterns.
        ( 1234,  211, 'v1.10', NULL,    'CROSS', 'S',   6, NULL, NULL, NULL, NULL),
        ( 1235,  211, 'v1.10', NULL,    'CROSS', 'S',  14, NULL, NULL, NULL, NULL),
        ( 1236,  211, 'v1.10', NULL,    'CROSS', 'D',   4, NULL, NULL, NULL, NULL),
        (10382, 1212, 'R5',    'r6',    'CROSS', 'HDB', 3, 'HALF-DOUBLE', 11423, NULL, NULL), -- Eres Para Mi.
        ( 3197,   28, 'R5',    NULL,    'CROSS', 'HDB', 9, 'HALF-DOUBLE', 11425, NULL, 'v1.03'), -- Dr. M keeps HDB8 in Infinity.
        ( 1253,  214, 'v1.10', NULL,    'CROSS', 'D',  13, NULL,          NULL,  NULL, NULL), -- Elise: Fiesta 2 patterns.
        ( 1254,  214, 'v1.10', NULL,    'CROSS', 'D',  16, NULL,          NULL,  NULL, NULL),
        ( 1262,  214, 'v1.10', NULL,    'CROSS', 'R',  15, 'TWO PLAYERS', 11429, NULL, NULL),
        ( 3563,  405, 'v1.06', NULL,    'CROSS', 'S',  17, 'CRAZY',      NULL, NULL, NULL), -- Guitar Man: reuse the NX2 beta IDs.
        ( 3562,  405, 'v1.06', NULL,    'CROSS', 'D',  20, 'NIGHTMARE',  NULL, NULL, NULL),
        ( 1287,  217, 'v1.06', NULL,    'CROSS', 'D',  13, NULL,         NULL, NULL, NULL), -- Hypnosis (SynthWulf Mix).
        ( 1289,  217, 'v1.06', NULL,    'CROSS', 'D',  20, NULL,         NULL, NULL, NULL),
        (10289, 1253, 'R5',    'r6',    'CROSS', 'HDB', 2, 'HALF-DOUBLE', 11439, NULL, NULL), -- Let the Sunshine.
        ( 1275,  216, 'v1.10', NULL,    'CROSS', 'S',  18, NULL,          NULL,  NULL, NULL), -- Love Is A Danger Zone (Cranky Mix).
        ( 2581,  216, 'v1.10', NULL,    'CROSS', 'S',  19, NULL,          NULL,  NULL, NULL),
        ( 1277,  216, 'v1.10', NULL,    'CROSS', 'S',  22, NULL,          NULL,  NULL, NULL),
        ( 1280,  216, 'v1.10', NULL,    'CROSS', 'D',  20, NULL,          NULL,  NULL, NULL),
        ( 1281,  216, 'v1.10', NULL,    'CROSS', 'D',  24, NULL,          NULL,  NULL, NULL),
        ( 1282,  216, 'v1.10', NULL,    'CROSS', 'R',  14, 'TWO PLAYERS', 11440, NULL, NULL),
        ( 6555,   31, 'R5',    'v1.03', 'CROSS', 'HDB', 4, 'HALF-DOUBLE', 11449, NULL, NULL), -- Maria keeps HDB6 in the main branch.
        (10384, 1214, 'R5',    'r6',    'CROSS', 'HDB', 5, 'HALF-DOUBLE', 11449, NULL, NULL), -- Mexi Mexi leaves with the song.
        (10709,    7, 'v1.03', NULL,   'DELETE', NULL, NULL, NULL,     NULL, NULL, NULL), -- Mr. Larpus Easy S1.
        ( 1242,  212, 'v1.10', NULL,    'CROSS', 'S',   4, NULL, NULL, NULL, NULL), -- Passacaglia's Fiesta 2 patterns.
        ( 1245,  212, 'v1.10', NULL,    'CROSS', 'S',  16, NULL, NULL, NULL, NULL),
        ( 2579,  212, 'v1.10', NULL,    'CROSS', 'S',  19, NULL, NULL, NULL, NULL),
        ( 1246,  212, 'v1.10', NULL,    'CROSS', 'S',  20, NULL, NULL, NULL, NULL),
        ( 1238,  212, 'v1.10', NULL,    'CROSS', 'D',  12, NULL, NULL, NULL, NULL),
        ( 1239,  212, 'v1.10', NULL,    'CROSS', 'D',  17, NULL, NULL, NULL, NULL),
        ( 1240,  212, 'v1.10', NULL,    'CROSS', 'D',  22, NULL, NULL, NULL, NULL),
        ( 1241,  212, 'v1.10', NULL,    'CROSS', 'D',  24, NULL, NULL, NULL, NULL),
        (  214,   31, 'r12',   'v1.03', 'CROSS', 'S',  10, 'CRAZY', 11468, 'From "Party", stage 1', NULL),
        (10714,   65, 'v1.03', NULL,   'DELETE', NULL, NULL, NULL, NULL, NULL, NULL), -- Monkey Fingers Easy S1.
        (10277, 1251, 'R5',    'r6',   'CROSS', 'HDB', 5, 'HALF-DOUBLE', NULL, NULL, NULL), -- Everybody Half-Double.
        ( 1582,  270, 'v1.10', NULL,   'CROSS', 'S',  16, NULL, NULL, NULL, NULL), -- Rippin' It Up's Fiesta patterns.
        ( 1583,  270, 'v1.10', NULL,   'CROSS', 'D',   4, NULL, NULL, NULL, NULL),
        ( 1584,  270, 'v1.10', NULL,   'CROSS', 'D',  18, NULL, NULL, NULL, NULL),
        ( 1606,  274, 'v1.10', NULL,   'CROSS', 'S',   2, NULL, NULL, NULL, NULL), -- RE-RAVE's Fiesta 2 patterns.
        ( 1607,  274, 'v1.10', NULL,   'CROSS', 'S',   6, NULL, NULL, NULL, NULL),
        ( 1608,  274, 'v1.10', NULL,   'CROSS', 'S',  11, NULL, NULL, NULL, NULL),
        ( 2573,  274, 'v1.10', NULL,   'CROSS', 'S',  16, NULL, NULL, NULL, NULL),
        ( 1609,  274, 'v1.10', NULL,   'CROSS', 'S',  17, NULL, NULL, NULL, NULL),
        ( 1604,  274, 'v1.10', NULL,   'CROSS', 'D',  12, NULL, NULL, NULL, NULL),
        ( 1605,  274, 'v1.10', NULL,   'CROSS', 'D',  18, NULL, NULL, NULL, NULL),
        ( 2473,  428, 'Encore','v1.03','CROSS', 'D',  10, 'NIGHTMARE', 11501, NULL, NULL), -- My Friend reuses the Zero pattern.
        ( 1562,  267, 'v1.10', NULL,   'CROSS', 'S',  15, NULL, NULL, NULL, NULL), -- Switchback's Fiesta pattern by Criss.
        (  782,  126, 'r12',   'v1.03','CROSS', 'S',   9, 'CRAZY', 11518, 'From "Pop Style"', NULL),
        ( 6451,  434, 'Encore','v1.03','CROSS', 'HDB', 5, 'HALF-DOUBLE', NULL, NULL, NULL),
        ( 1598,  273, 'v1.10', NULL,   'CROSS', 'S',   3, NULL, NULL, NULL, NULL), -- Take Me Back's Fiesta 2 charts.
        ( 1599,  273, 'v1.10', NULL,   'CROSS', 'S',   7, NULL, NULL, NULL, NULL),
        ( 1600,  273, 'v1.10', NULL,   'CROSS', 'S',   9, NULL, NULL, NULL, NULL),
        ( 1601,  273, 'v1.10', NULL,   'CROSS', 'S',  17, NULL, NULL, NULL, NULL),
        ( 1602,  273, 'v1.10', NULL,   'CROSS', 'D',  10, NULL, NULL, NULL, NULL),
        ( 1603,  273, 'v1.10', NULL,   'CROSS', 'D',  16, NULL, NULL, NULL, NULL),
        (  797,  128, 'r12',   NULL,   'CROSS', 'S',  10, 'CRAZY', 11531, 'From "Pop Style", stage 4', NULL),
        (  837,  133, 'v1.10', NULL,   'CROSS', 'S',  19, NULL, NULL, NULL, NULL), -- Vacuum's Fiesta 2 pattern.
        ( 4261,  598, 'r14',   NULL,   'INSERT','S',  11, 'CRAZY', 11540, 'From "Sounds Like a Vospi", stage 2; course only.', NULL),
        ( 4273,  602, 'r14',   NULL,   'INSERT','S',  10, 'CRAZY', 11540, 'From "Sounds Like a Vospi", stage 1; course only.', NULL),
        ( 4274,  603, 'r12',   NULL,   'INSERT','S',  14, NULL,    11540, 'From "Heavy Metal", stage 3; course only.', NULL),
        ( 1591,  271, 'v1.10', NULL,   'CROSS', 'R',  18, 'FOUR PLAYERS', 11540, NULL, NULL),
        (10710,   10, 'v1.03', NULL,   'DELETE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 1597,  272, 'v1.10', NULL,   'CROSS', 'S',  17, NULL, NULL, NULL, NULL), -- Virtual Emotion's Fiesta 2 patterns.
        ( 1593,  272, 'v1.10', NULL,   'CROSS', 'D',  18, NULL, NULL, NULL, NULL),
        ( 1592,  272, 'v1.10', NULL,   'CROSS', 'R',  16, 'TWO PLAYERS', 11544, NULL, NULL),
        ( 3222,   40, 'R5',    NULL,   'CROSS', 'HDB', 8, 'HALF-DOUBLE', 11544, NULL, NULL),
        (10712,   34, 'v1.03', NULL,   'DELETE',NULL,NULL,NULL, NULL, NULL, NULL),
        ( 3225,   34, 'R5',    NULL,   'CROSS', 'HDB', 8, 'HALF-DOUBLE', 11550, NULL, 'v1.09'),
        ( 1547,  265, 'v1.10', NULL,   'CROSS', 'S',   3, NULL, NULL, NULL, NULL), -- Y2Z's Fiesta 2 patterns.
        ( 1548,  265, 'v1.10', NULL,   'CROSS', 'S',   6, NULL, NULL, NULL, NULL),
        ( 1549,  265, 'v1.10', NULL,   'CROSS', 'S',   9, NULL, NULL, NULL, NULL),
        ( 1550,  265, 'v1.10', NULL,   'CROSS', 'S',  16, NULL, NULL, NULL, NULL),
        ( 1551,  265, 'v1.10', NULL,   'CROSS', 'D',   9, NULL, NULL, NULL, NULL),
        ( 1552,  265, 'v1.10', NULL,   'CROSS', 'D',  17, NULL, NULL, NULL, NULL),
        ( 1628,  278, 'v1.10', NULL,   'CROSS', 'D',  12, NULL, NULL, NULL, NULL), -- Xuxa's Fiesta 2 patterns.
        ( 1629,  278, 'v1.10', NULL,   'CROSS', 'D',  18, NULL, NULL, NULL, NULL),
        ( 1630,  278, 'v1.10', NULL,   'CROSS', 'R',  14, 'TWO PLAYERS', 11550, NULL, NULL),
        ( 1631,  278, 'v1.10', NULL,   'CROSS', 'S',   3, NULL, NULL, NULL, NULL),
        ( 1632,  278, 'v1.10', NULL,   'CROSS', 'S',   5, NULL, NULL, NULL, NULL),
        ( 1633,  278, 'v1.10', NULL,   'CROSS', 'S',   9, NULL, NULL, NULL, NULL),
        ( 1634,  278, 'v1.10', NULL,   'CROSS', 'S',  14, NULL, NULL, NULL, NULL),
        (  785,  127, 'r12',   NULL,   'CROSS', 'S',   8, 'CRAZY', 11551, 'From "Pop Style", stage 1', 'v1.03'),
        (10715,  127, 'v1.03', NULL,   'DELETE',NULL,NULL,NULL, NULL, NULL, NULL),
        ( 3859,  559, 'r6',    'r14',  'INSERT','R',   9, 'TWO PLAYERS', 11551, NULL, NULL),
        ( 1164,  201, 'v1.10', NULL,   'CROSS', 'S',  22, NULL, NULL, NULL, NULL),
        ( 1263,  215, 'v1.10', NULL,   'CROSS', 'R',  19, 'TWO PLAYERS', 11555, NULL, NULL),
        ( 1266,  215, 'v1.10', NULL,   'CROSS', 'D',  19, NULL, NULL, NULL, NULL),
        ( 1267,  215, 'v1.10', NULL,   'CROSS', 'D',  23, NULL, NULL, NULL, NULL),
        ( 1269,  215, 'v1.10', NULL,   'CROSS', 'S',   9, NULL, NULL, NULL, NULL),
        ( 1270,  215, 'v1.10', NULL,   'CROSS', 'S',  15, NULL, NULL, NULL, NULL),
        ( 1271,  215, 'v1.10', NULL,   'CROSS', 'S',  19, NULL, NULL, NULL, NULL),
        ( 1272,  215, 'v1.10', NULL,   'UPDATE', NULL, NULL, NULL, NULL, 'The revised S23 pattern was ported to Infinity with local changes.', NULL),
        ( 2577,  215, 'v1.10', NULL,   'CROSS', 'D',  24, NULL, NULL, NULL, NULL),
        ( 2580,  215, 'v1.10', NULL,   'CROSS', 'D',  26, NULL, NULL, NULL, NULL),
        (10840,  205, 'v1.10', NULL,   'DELETE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 3970,  276, 'r6',    NULL,   'INSERT','R',  11, 'TWO PLAYERS', 11555, NULL, NULL),
        ( 3969,  276, 'v1.06', NULL,   'INSERT', NULL, NULL, NULL, NULL, 'Unlock condition: Complete "Rain of a Thousand Sparks".', NULL),
        ( 3971,  276, 'v1.06', NULL,   'INSERT', NULL, NULL, NULL, NULL, 'Unlock condition: Complete "Spark of a Thousand Rains".', NULL),
        ( 4284,  606, 'r12',   NULL,   'INSERT','S',   9, 'HARD', 11555, 'From "Exclusives", stage 3; course only.', NULL),
        ( 3199,   29, 'R5',    NULL,   'CROSS', 'HDB', 2, 'HALF-DOUBLE', NULL, NULL, 'v1.03'),
        (  199,   29, 'r12',   NULL,   'CROSS', 'S',  11, 'CRAZY', 11559, 'From "Party", stage 3', 'v1.03'),
        ( 3769,  209, 'r6',    NULL,   'DELETE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 3771,  209, 'r6',    NULL,   'DELETE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 3769,  209, 'v1.09', NULL,   'REVIVE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 3771,  209, 'v1.09', NULL,   'REVIVE', NULL, NULL, NULL, NULL, NULL, NULL),
        ( 3763,  209, 'r14',   NULL,   'INSERT','S',  13, 'CRAZY', 11559,
          'From "Impenetrable Defenses", stage 4; course only.', NULL)
)
SELECT c.chartId, v.versionId, stop.versionId AS cutoffVersionId, x.operation, x.mode, x.level, x.role,
       coalesce(x.allocationOrder, c.chartId) AS allocationOrder, x.description,
       redundant.versionId AS redundantCrossVersionId
FROM appearances x JOIN chart c USING (chartId, songId)
JOIN _audit22_version v USING (patch)
LEFT JOIN _audit22_version stop ON stop.patch = x.cutoffPatch
LEFT JOIN _audit22_version redundant ON redundant.patch = x.redundantCrossPatch;

-- Rating corrections preserve both the chart ID and unrelated mix history.
CREATE TEMP VIEW _audit22_rating AS
WITH fixes(chartId, songId, patch, mode, level, allocationOrder) AS (
    VALUES
        ( 2295,  392, 'r6',     'D',   9, NULL),  -- 2006. LOVE SONG: PRO R5 D10; PRO 2 D9.
        (  720,  110, 'R5',     'D',  11, 11402), -- BEMERA: allocate with this batch to preserve earlier rating IDs.
        (10256, 1248, 'R5',     'S',   9, NULL),  -- Bambole Hard keeps S8 in Initial.
        (  172,   26, 'Encore', 'D',   9, NULL),  -- Beat of The War Freestyle keeps D12 in Infinity.
        ( 3187,   26, 'Encore', 'HDB', 7, 11403),
        (11043, 1381, 'R5',     'HDB', 3, 11404), -- Be My Friend: allocate with this batch.
        (   25,    4, 'Encore', 'D',  13, 11406), -- Beethoven Virus: D12 up to Encore, D20 in Infinity.
        (  733,  114, 'v1.03',  'D',   6, NULL),  -- Beat # No.4: Infinity uses Double, not Double Performance.
        (  326,   47, 'Encore', 'D',   9, 11411), -- Beat of The War 2 Freestyle keeps D12 in Infinity.
        ( 4236,  591, 'v1.07',  'R',  13, 11411), -- Blow Full Song retains R14 from v1.10.
        ( 4236,  591, 'v1.10',  'R',  14, NULL),
        ( 3820,  554, 'v1.03',  'S',  20, 11411), -- Boulafacet keeps S22 and D24 from v1.09.
        ( 3822,  554, 'v1.03',  'D',  22, 11411),
        ( 3823,  554, 'r14',    'R',  11, 11411),
        ( 3823,  554, 'v1.10',  'R',  15, 11411),
        (10063, 1210, 'Encore', 'D',  10, 11420), -- Clap Your Hands: preserve the Initial and R5 ratings.
        (11014, 1210, 'Encore', 'S',   3, 11420),
        ( 3032,  486, 'v1.03',  'S',   5, NULL),  -- Devil's Spirit S5 reuses rating 40975.
        (  496,   76, 'Encore', 'D',  10, 11421), -- Dignity Freestyle keeps D13 in Infinity.
        (  677,  103, 'Encore', 'S',  10, 11421), -- Do U Know That-Old School.
        (  674,  103, 'Encore', 'D',  12, 11421),
        ( 3863,  208, 'v1.03',  'S',  19, 11434), -- Dream To Nightmare's earlier Infinity ratings.
        ( 3865,  208, 'v1.09',  'D',  24, 11434), -- Replace v1.09 in place; a move on rerun would move D24.
        ( 3865,  208, 'v1.10',  'D',  27, NULL),  -- Reuse the existing D27 rating (47227).
        (  104,   16, 'R5',     'D',   8, NULL),  -- Hypnosis Freestyle returns as D7 in Infinity.
        (  104,   16, 'v1.03',  'D',   7, NULL),
        (  107,   16, 'v1.03',  'S',  12, NULL),  -- Preserve S15 from v1.09.
        ( 4095,  216, 'v1.10',  'R',  20, 11440), -- Cranky Mix: keep R22 in the earlier Infinity releases.
        (  287,   41, 'Initial','S',  10, 11444), -- Csikos Post: S10 through PRO 2, S13 from Infinity.
        (  287,   41, 'v1.03',  'S',  13, NULL),
        (   50,    7, 'Encore', 'D',  10, NULL),  -- Mr. Larpus Freestyle keeps D9 in Initial and D14 from v1.09.
        ( 3928,  566, 'v1.10',  'S',  15, 11453), -- Man vs Mountain keeps S10 through v1.09.
        ( 3933,  567, 'v1.03',  'S',   5, 11453), -- Maslo's earlier Infinity ratings.
        ( 3936,  567, 'v1.03',  'D',   4, 11453),
        ( 4114,  580, 'v1.10',  'D',  18, NULL),  -- Nervous Arcade retains D19 through v1.09.
        ( 4270,  600, 'v1.03',  'D',  21, 11458), -- Nervous Full retains D22 from v1.09.
        ( 4134,  212, 'v1.10',  'D',  25, 11461), -- Passacaglia's separate #1241 supplies late D24.
        ( 3702,  268, 'r14',    'R',   7, 11461), -- Ladybug keeps R8 before r14 and R13 from Infinity v1.09.
        ( 3709,  548, 'Encore', 'HDB', 6, 11468), -- Love Eternal keeps HDB5 in R5 and HDB9 in Infinity.
        (  368,   53, 'r6',     'S',  14, 11468), -- Keep S15 in PRO and S20 in Infinity.
        (  351,   50, 'Initial','S',  14, 11468), -- Keep S21 in Infinity.
        (  297,   43, 'R5',     'D',  14, 11477), -- Final Audition Ep. 1 keeps D13 in Initial and D21 in Infinity.
        (  632,   97, 'v1.03',  'S',  10, NULL),  -- Pumptris Quattro reuses the existing non-performance ratings.
        (  633,   97, 'v1.03',  'D',   2, NULL),
        ( 3523,  427, 'Initial','S',   3, 11483), -- Mr. Fire Fighter returns at S2.
        ( 3523,  427, 'v1.03',  'S',   2, NULL),
        (  360,   51, 'Initial','D',   5, 11483), -- Phantom keeps DP7 in Infinity.
        ( 4000,  266, 'v1.10',  'S',   5, NULL),  -- Rockhill keeps S6 in v1.09.
        (  362,   52, 'r6',     'D',  12, 11488), -- Papa Gonzales keeps D13 in PRO and D18 in Infinity.
        ( 1194,  204, 'v1.10',  'S',  18, 11498), -- Smells Like A Chocolate's ESC pattern.
        ( 4031,  280, 'v1.03',  'R',  19, 11501), -- Star Command keeps R13 in PRO 2 and R22 from v1.09.
        ( 3742,  551, 'Initial','S',   3, 11501), -- Stop! & Go keeps S5 from v1.09.
        ( 6500,  428, 'Initial','S',   5, 11501), -- My Friend's earlier Hard rating.
        ( 6500,  428, 'R5',     'S',   4, NULL),
        ( 9961, 1184, 'R5',     'S',  10, 11507), -- Hold the Line keeps S9 in Initial.
        (  468,   71, 'Initial','D',   4, NULL),  -- HOT uses the existing D4 rating in PRO and PRO 2.
        ( 9941, 1181, 'R5',     'S',  12, 11507), -- Hyun Jin Young Go Jin Young Go.
        ( 9945, 1181, 'R5',     'D',  13, 11507),
        (  203,   30, 'v1.10',  'R',  20, 11518), -- Love is a Danger Zone keeps R19 before v1.10.
        ( 3221,   36, 'v1.03',  'D',  15, 11522),
        ( 5318,   36, 'v1.10',  'R', '??',11522),
        (  487,   74, 'Encore', 'D',  12, 11522),
        (  681,  104, 'R5',     'S',  12, 11522),
        (  682,  104, 'R5',     'D',   7, 11522),
        ( 6450,  434, 'Encore', 'S',  10, 11522),
        ( 3893,  562, 'v1.03',  'D',  10, 11522),
        ( 3894,  562, 'v1.03',  'D',  21, 11522),
        (  963,  164, 'v1.10',  'R',  22, 11535), -- Tepris keeps R20 through v1.09.
        ( 4194,  453, 'v1.10',  'D',  22, NULL),  -- THE REVOLUTION keeps D21 through v1.09.
        ( 9910, 1176, 'Initial','D',   5, 11535),
        ( 9910, 1176, 'R5',     'D',   4, NULL),
        ( 4275,  603, 'v1.03',  'D',  25, 11540), -- Star Command Full keeps D24 from v1.09.
        ( 4275,  603, 'v1.09',  'D',  24, NULL),
        (  699,  107, 'r6',     'D',  14, 11540), -- Final Audition Ep. 2-1 keeps D15 in PRO and D22 in Infinity.
        ( 3913,  564, 'r12',    'S',   8, NULL),  -- The r12 update confirms S8; retain the existing r6 entry.
        ( 4062,  271, 'v1.03',  'S',  10, 11540), -- Preserve the v1.09 S8.
        (  715,  109, 'R5',     'D',  15, 11544), -- WI-EX-DOC-VA keeps its PRO Initial and Infinity levels.
        (  717,  109, 'R5',     'S',  14, 11544),
        (  235,   35, 'R5',     'HDB', 9, 11544),
        ( 3756,  272, 'Initial','D',   8, 11544),
        ( 3222,   40, 'v1.03',  'HDB', 9, NULL),
        (  232,   34, 'R5',     'D',   8, NULL),
        ( 3774,  278, 'Encore', 'S',   3, 11550), -- Xuxa keeps its earlier and Infinity levels.
        ( 3775,  278, 'Encore', 'S',   4, NULL),
        (  343,   49, 'R5',     'D',  14, 11550),
        (  404,   59, 'R5',     'S',  13, 11550),
        (  405,   59, 'R5',     'D',  11, 11550),
        ( 3887,  201, 'v1.03',  'R',  13, 11551), -- Gargoyle Routine keeps R15 from v1.09.
        ( 9940, 1180, 'Initial','D',  10, 11551), -- Handsome Character That Pass keeps the D11 ID in R5.
        ( 9940, 1180, 'R5',     'D',  11, NULL),
        (10840,  205, 'v1.03',  'R',  13, 11555), -- Necromancy Routine keeps R9 in PRO 2.
        (10841,  205, 'v1.03',  'S',   2, 11555),
        ( 3970,  276, 'v1.10',  'R',  16, 11555), -- Rainspark keeps R15 in v1.09.
        ( 3199,   29, 'v1.03',  'HDB', 4, 11559)
), ratings AS (
    SELECT c.chartId, v.versionId, x.mode, x.level, coalesce(x.allocationOrder, c.chartId) AS allocationOrder
    FROM fixes x JOIN chart c USING (chartId, songId)
    JOIN _audit22_version v USING (patch)
    UNION ALL
    SELECT chartId, versionId, mode, level, allocationOrder FROM _audit22_new_chart
    UNION ALL
    SELECT chartId, versionId, mode, level, allocationOrder FROM _audit22_chart_appearance
)
SELECT x.chartId, x.versionId, m.modeId, d.difficultyId, x.allocationOrder
FROM ratings x JOIN mode m ON m.internalAbbreviation = x.mode
JOIN difficulty d ON d.value = x.level OR (x.level = '??' AND d.difficultyId = 50);

-- Stepmaker corrections on existing patterns.
CREATE TEMP VIEW _audit22_stepmaker_fix AS
WITH fixes(chartId, songId, oldCredit, newCredit) AS (
    VALUES
        (3127,  24, 'ANDAMIRO', 'K. WARD'),   -- Another Truth S1 Easy.
        (3816, 279, 'VYHD', 'M. CANNON'),     -- Be Alive Routine.
        (5012, 176, 'KETERNAL', 'K//ETERNAL'), -- Butterfly Arcade D19.
        (5157, 700, 'K//ETERNAL', 'V. KIM'),  -- Butterfly Full Song D18.
        (10701, 858, 'ANDAMIRO', 'E. HOLNIKER'), -- Deadbeat Boyfriend.
        (10702, 858, 'ANDAMIRO', 'E. HOLNIKER'),
        (10703, 858, 'ANDAMIRO', 'E. HOLNIKER'),
        (10704, 858, 'ANDAMIRO', 'E. HOLNIKER'),
        (10705, 858, 'ANDAMIRO', 'E. HOLNIKER'),
        (10706, 858, 'ANDAMIRO', 'J. DREAD'),
        ( 3692, 547, 'J. DREAD', 'J. CASARINO'), -- Kitty Cat Half-Double.
        ( 3678, 546, 'J. CASARINO', 'K. WARD'), -- Into My Dream Easy.
        ( 5015, 431, 'ANDAMIRO', 'J. DREAD'),  -- D Gang Nightmare and Routine.
        ( 5016, 431, 'ANDAMIRO', 'G. MARCHAN'),
        ( 3939, 567, 'VYHD', 'M. CANNON'), -- Maslo Arcade Routine.
        ( 4011, 204, 'VYHD', 'M. CANNON'), -- Smells Like A Chocolate Arcade Normal and Hard.
        ( 4012, 204, 'VYHD', 'M. CANNON'),
        ( 4045, 576, 'VYHD', 'M. CANNON'), -- Tell Me A Story.
        ( 4046, 576, 'VYHD', 'M. CANNON'),
        ( 4047, 576, 'VYHD', 'M. CANNON'),
        ( 5169, 704, 'ANDAMIRO', 'K. WARD'), -- Summer (Speedy Mix).
        ( 5170, 704, 'ANDAMIRO', 'K. WARD'),
        ( 5171, 704, 'ANDAMIRO', 'K. WARD'),
        ( 5172, 704, 'ANDAMIRO', 'C. FOY'),
        ( 5173, 704, 'ANDAMIRO', 'J. CASARINO'),
        ( 5174, 704, 'ANDAMIRO', 'C. FOY'),
        ( 5175, 704, 'ANDAMIRO', 'N. PSYHOGIOS'),
        ( 3978, 207, 'VYHD', 'M. CANNON'), -- Rave Until The Night Is Over Routine.
        (10694, 1359, 'ANDAMIRO', 'K. WARD'), -- Oasis.
        (10695, 1359, 'ANDAMIRO', 'K. WARD'),
        (10696, 1359, 'ANDAMIRO', 'K. WARD'),
        (10697, 1359, 'ANDAMIRO', 'K. WARD'),
        (10698, 1359, 'ANDAMIRO', 'J. DREAD'),
        (10699, 1359, 'ANDAMIRO', 'J. DREAD'),
        ( 3703,  548, 'J. DREAD', 'K. WARD'), -- Love Eternal Easy.
        ( 5318,   36, 'K//ETERNAL', 'The Sexy Boys Club'),
        ( 3152,   10, 'ANDAMIRO', 'K. WARD'), -- Turkey March Easy.
        (  233,   34, 'ANDAMIRO', 'BPM'), -- Winter D17.
        ( 4073,  578, 'B. GOODE', 'CREVOLOUS'),
        ( 4074,  578, 'B. GOODE', 'CREVOLOUS'),
        ( 3557,  108, 'ANDAMIRO', 'K. WARD'), -- Final Audition Ep. 2-2 Easy.
        ( 5017,   15, 'ANDAMIRO', 'K. WARD'), -- Ignition Starts's four PRO patterns.
        ( 5018,   15, 'ANDAMIRO', 'K. WARD'),
        ( 5020,   15, 'ANDAMIRO', 'J. DREAD'),
        ( 5023,   15, 'ANDAMIRO', 'J. DREAD')
)
SELECT c.chartId, old.stepmakerId AS oldId, new.stepmakerId AS newId
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN stepmaker old ON old.internalTitle = x.oldCredit COLLATE NOCASE
JOIN stepmaker new ON new.internalTitle = x.newCredit COLLATE NOCASE;

-- Add or replace credits on individual songs; allocate an artist ID only when needed.
CREATE TEMP VIEW _audit22_music_credit AS
WITH credits(songId, artist, prefix, newArtistId, oldArtistId) AS (
    -- VKIM lists KahruNYA separately in both the music and step credits.
    -- https://www.youtube.com/watch?v=xIgZnlIS7RY
    -- https://www.youtube.com/watch?v=RAgCX0moqjk
    VALUES
        (607, 'KahruNYA',   'remixed by', NULL, NULL),
        (608, 'Kimsynth',   'remixed by', NULL, NULL), -- Blowin It Up; VKIM's music alias.
        (591, 'Mojo',       'feat.',      610, NULL), -- Blow Full Song only.
        (702, 'CanBlaster', NULL,         611, 191),  -- Keep the original credit on Dawgs In Da House.
        (211, 'Miss Amani', 'feat.',      612, NULL), -- Electric Arcade and Full Song.
        (594, 'Miss Amani', 'feat.',      612, NULL),
        (583, 'Sanxion7',   'remixed by', NULL, NULL), -- Solitary (Sanxion7 Mix) debuts in Infinity v1.03.
        (722, 'k//eternal', 'remixed by', NULL, NULL)
)
SELECT x.songId, x.artist, x.prefix, x.newArtistId, x.oldArtistId
FROM credits x JOIN song s USING (songId);

-- Keep any event already at the destination and remove its obsolete source event.
UPDATE OR IGNORE chartVersion AS e SET versionId = x.newVersionId
FROM _audit22_move x
WHERE (e.chartId, e.versionId) = (x.chartId, x.oldVersionId);

DELETE FROM chartVersion
WHERE (chartId, versionId) IN (SELECT chartId, oldVersionId FROM _audit22_move);

-- Correct the shared mission chain in the song and chart notes.
CREATE TEMP VIEW _audit22_mission_note AS
SELECT versionId,
       'Unlock condition: Pass Ritual of Light to unlock Gargoyle Infinity mission. Pass it to unlock Corrupted Storm mission. Pass it.' AS oldText,
       'Unlock condition for normal play: Pass Ritual of Light to unlock Corrupted Storm, then pass Corrupted Storm.' AS newText
FROM _audit22_version WHERE patch = 'v1.10';

UPDATE songVersion AS e
SET internalDescription = replace(e.internalDescription, x.oldText, x.newText)
FROM _audit22_mission_note x
WHERE (e.songId, e.versionId) = (722, x.versionId)
  AND instr(e.internalDescription, x.oldText) > 0;

UPDATE chartVersion AS e
SET internalDescription = replace(e.internalDescription, x.oldText, x.newText)
FROM _audit22_mission_note x CROSS JOIN chart c
WHERE (e.chartId, e.versionId) = (c.chartId, x.versionId)
  AND c.songId = 722 AND c.chartId BETWEEN 5324 AND 5328
  AND instr(e.internalDescription, x.oldText) > 0;
DROP VIEW _audit22_mission_note;

-- Correct chart notes without changing the rest of their text.
WITH fixes(chartId, songId, patch, oldText, newText) AS (
    VALUES
        (5201, 708, 'v1.10', 'Western Rhythm Actrain', 'Western Stylish Rhythm Actrain'),
        (5267, 716, 'v1.10', 'Western Rhythm Actrain', 'Western Stylish Rhythm Actrain'),
        (4983, 651, 'v1.10', 'Western Rhythm Actrain', 'Western Stylish Rhythm Actrain'),
        (5345, 725, 'v1.10', 'TaroNukable!!', 'Taronukable!'),
        (5346, 725, 'v1.10', 'TaroNukable!!', 'Taronukable!'),
        (5347, 725, 'v1.10', 'TaroNukable!!', 'Taronukable!'),
        (5348, 725, 'v1.10', 'TaroNukable!!', 'Taronukable!'),
        (3725, 549, 'v1.03', 'Unlock condition: Clear "Encore" train',
                            'Unlock condition for normal play: Clear the "Encore" Music Train with a grade above F.'),
        (4188, 453, 'v1.03', 'Unlock condition: Clear "Doom''s Fear Fall" train',
                            'Unlock condition: Clear "Doom''s Fear Fall" with a grade higher than F.'),
        (3970, 276, 'v1.09', 'Routine rerated to R15; edited by ZELLLOOO.', 'Routine rerated to R15.')
)
UPDATE chartVersion AS e
SET internalDescription = replace(e.internalDescription, x.oldText, x.newText)
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN _audit22_version v USING (patch)
WHERE (e.chartId, e.versionId) = (c.chartId, v.versionId)
  AND instr(e.internalDescription, x.oldText) > 0;

-- Summer's Easy returned with a revision of the same K. Ward pattern.
WITH note(description) AS (
    VALUES ('Easy pattern revised from S1 to S2.')
)
UPDATE chartVersion AS e
SET internalDescription = coalesce(nullif(e.internalDescription, '') || char(10), '') || note.description
FROM note CROSS JOIN chart c JOIN _audit22_version v ON v.patch = 'v1.10'
WHERE (c.chartId, c.songId) = (5169, 704)
  AND (e.chartId, e.versionId) = (c.chartId, v.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
  AND instr(coalesce(e.internalDescription, ''), note.description) = 0;

-- Remove mistaken breaks in availability without changing the associated ratings.
WITH fixes(chartId, songId, patch, operation) AS (
    VALUES
        (3622, 541, 'v1.03', 'DELETE'), -- Coming Out Routine remained available.
        (3622, 541, 'v1.09', 'REVIVE'),
        (3693, 547, 'v1.03', 'DELETE'), -- Kitty Cat Routine remained available.
        (3693, 547, 'v1.09', 'REVIVE'),
        (3222,  40, 'v1.09', 'INSERT'), -- Vook already carries over from R5.
        (4073, 578, 'v1.03', 'DELETE'), -- These two We Are Loud charts were absent until v1.09.
        (4074, 578, 'v1.03', 'DELETE'),
        (10840, 205, 'v1.03', 'DELETE'), -- Necromancy's Routine and Easy carry over into Infinity.
        (10841, 205, 'v1.03', 'DELETE')
)
DELETE FROM chartVersion
WHERE (chartId, versionId, operationId) IN (
    SELECT x.chartId, v.versionId, o.operationId
    FROM fixes x JOIN chart c USING (chartId, songId)
    JOIN _audit22_version v USING (patch)
    JOIN operation o ON o.internalTitle = x.operation
);

-- The Necromancy performance patterns never crossed over to Infinity.
CREATE TEMP VIEW _audit22_withdrawn_crossover AS
WITH fixes(chartId, songId, patch) AS (
    VALUES (1203, 205, 'v1.09'), (1204, 205, 'v1.09')
)
SELECT c.chartId, v.versionId
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN _audit22_version v USING (patch);

DELETE FROM chartVersion
WHERE (chartId, versionId) IN (SELECT chartId, versionId FROM _audit22_withdrawn_crossover)
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS');

DELETE FROM chartRatingVersion
WHERE (chartId, versionId) IN (SELECT chartId, versionId FROM _audit22_withdrawn_crossover);

DELETE FROM chartLabelVersion
WHERE (chartLabelId, versionId) IN (
    SELECT l.chartLabelId, x.versionId
    FROM _audit22_withdrawn_crossover x JOIN chartLabel l USING (chartId)
);
DROP VIEW _audit22_withdrawn_crossover;

-- These are first appearances after moving the obsolete PRO 2 debuts.
UPDATE chartVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
FROM chart c JOIN _audit22_version v ON v.patch = 'v1.09'
WHERE c.songId = 578 AND c.chartId IN (4073, 4074)
  AND (e.chartId, e.versionId) = (c.chartId, v.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE');

UPDATE OR IGNORE chartRatingVersion AS e SET versionId = x.newVersionId
FROM _audit22_move x
WHERE x.moveRating AND (e.chartId, e.versionId) = (x.chartId, x.oldVersionId);

DELETE FROM chartRatingVersion
WHERE (chartId, versionId) IN (SELECT chartId, oldVersionId FROM _audit22_move WHERE moveRating);

UPDATE OR IGNORE chartLabelVersion AS e SET versionId = x.newVersionId
FROM _audit22_label_move x
WHERE (e.chartLabelId, e.versionId) = (x.chartLabelId, x.oldVersionId);

DELETE FROM chartLabelVersion
WHERE (chartLabelId, versionId) IN (SELECT chartLabelId, oldVersionId FROM _audit22_label_move);

-- Remove only spurious label introductions; keep the chart and its earlier metadata.
WITH fixes(chartId, songId, patch, labelTitle) AS (
    -- ASDF S18 is playable normally in Infinity; the QE612 origin stays in chartVersion.
    VALUES (5011, 191, 'v1.10', 'QUEST WORLD'),
           (3598, 178, 'v1.09', 'MUSIC TRAIN'),
           (4188, 453, 'v1.03', 'MUSIC TRAIN'),
           (3582, 390, 'v1.09', 'MUSIC TRAIN'),
           (3583, 390, 'v1.09', 'MUSIC TRAIN'),
           (3584, 390, 'v1.09', 'MUSIC TRAIN'),
           (3585, 390, 'v1.09', 'MUSIC TRAIN'),
           (3586, 390, 'v1.09', 'MUSIC TRAIN')
)
DELETE FROM chartLabelVersion
WHERE (chartLabelId, versionId) IN (
    SELECT l.chartLabelId, v.versionId
    FROM fixes x JOIN chart c USING (chartId, songId)
    JOIN chartLabel l USING (chartId) JOIN label n USING (labelId)
    JOIN _audit22_version v USING (patch)
    WHERE n.internalTitle = x.labelTitle
)
AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

-- Solitary's unlock condition stays; remove only the course label in Infinity.
CREATE TEMP VIEW _audit22_solitary_train_label AS
SELECT l.chartLabelId
FROM chartLabel l JOIN chart c USING (chartId) JOIN label n USING (labelId)
WHERE (l.chartLabelId, c.chartId, c.songId) = (44746, 4153, 583)
  AND n.internalTitle = 'MUSIC TRAIN';

DELETE FROM chartLabelVersion
WHERE chartLabelId IN (SELECT chartLabelId FROM _audit22_solitary_train_label)
  AND versionId IN (
      SELECT v.versionId FROM version v JOIN mix m USING (mixId) WHERE m.internalTitle = 'Infinity'
  );

DELETE FROM chartLabel
WHERE chartLabelId IN (SELECT chartLabelId FROM _audit22_solitary_train_label)
  AND NOT EXISTS (SELECT 1 FROM chartLabelVersion e WHERE e.chartLabelId = chartLabel.chartLabelId);
DROP VIEW _audit22_solitary_train_label;

-- An existing ID may be reused on a rerun only for its original owner.
INSERT INTO chart (chartId, songId)
SELECT x.chartId, x.songId
FROM _audit22_new_chart x LEFT JOIN chart c USING (chartId)
WHERE c.chartId IS NULL OR c.songId <> x.songId;

WITH credits AS (
    SELECT DISTINCT x.stepmaker FROM _audit22_new_chart x
    WHERE x.stepmaker IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM stepmaker s WHERE s.internalTitle = x.stepmaker COLLATE NOCASE)
)
INSERT INTO stepmaker (stepmakerId, internalTitle)
SELECT (SELECT max(stepmakerId) FROM stepmaker) + row_number() OVER (ORDER BY stepmaker),
       stepmaker
FROM credits;

INSERT INTO stepmaker (stepmakerId, internalTitle)
WITH credits(stepmakerId, internalTitle, chartId, songId) AS (
    VALUES (167, 'J. BOLT', 10794, 1372), (168, 'The Sexy Boys Club', 5318, 36)
)
SELECT x.stepmakerId, x.internalTitle
FROM credits x JOIN chart c USING (chartId, songId)
WHERE NOT EXISTS (SELECT 1 FROM stepmaker s WHERE s.internalTitle = x.internalTitle COLLATE NOCASE);

INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT x.chartId, s.stepmakerId, 0, ''
FROM _audit22_new_chart x JOIN stepmaker s ON s.internalTitle = x.stepmaker COLLATE NOCASE
WHERE 1
ON CONFLICT (chartId, stepmakerId) DO NOTHING;

WITH additions(chartId, songId, stepmakerId) AS (
    VALUES
        (10709,    7, 59), -- Mr. Larpus Easy.
        (10713,   41, 59), -- Csikos Post Easy.
        (10717,  431, 59), -- D Gang Easy.
        (10774, 1366, 53), -- Cosmic Unconsciousness S9, E. Holniker.
        (10776, 1367, 60), -- Cowgirl S8, G. Marchan.
        (11013, 1210, 59), -- Clap Your Hands S1, K. Ward.
        (10707,  858, 81), -- Deadbeat Boyfriend, M. Cannon.
        (10729, 1360, 59), -- Epilogue.
        (10730, 1360, 59),
        (10731, 1360, 59),
        (10732, 1360, 59),
        (10733, 1360, 68),
        (10734, 1360, 58),
        (10735, 1360, 58),
        (10736, 1361, 59), -- Euphoria; the #10739 credits are ordered by stepmaker ID.
        (10739, 1361, 59),
        (10739, 1361, 72),
        (10740, 1361, 58),
        (10741, 1361, 58),
        (10742, 1361, 68),
        (11453, 1359, 59), -- Oasis Half-Double: K. Ward follows J. Dread.
        (10786, 1371, 79), -- Poco Loco.
        (10787, 1371, 79),
        (10788, 1371, 53),
        (10789, 1371, 58),
        (10790, 1371, 58),
        (10743, 1362, 59), -- London Bridge.
        (10744, 1362, 59),
        (10745, 1362, 59),
        (10746, 1362, 59),
        (10747, 1362, 58),
        (10748, 1362, 58),
        (10749, 1362, 68),
        (10714,   65, 59), -- Monkey Fingers Easy.
        (11482, 1402, 53), -- E. Holniker follows S. Hanson.
        (11360, 1427, 58), -- Round and Round Nightmare.
        (10750, 1363, 59), -- Style On My Speed Dial.
        (10751, 1363, 59),
        (10752, 1363, 59),
        (10753, 1363, 59),
        (10754, 1363, 58),
        (10755, 1363, 58),
        (10756, 1363, 58),
        (11299, 1418, 58), -- Riders, Unite! Half-Double.
        (10757, 1364, 59), -- Tension; #10760 lists C. Foy first.
        (10758, 1364, 59),
        (10759, 1364, 59),
        (10759, 1364, 72),
        (10760, 1364, 72),
        (10760, 1364, 59),
        (10761, 1364, 58),
        (10762, 1364, 58),
        (10763, 1364, 58),
        (10791, 1372, 53), -- Hanky Panky.
        (10792, 1372, 53),
        (10793, 1372, 53),
        (10772,  426, 59), -- Go Easy.
        (10767, 1365, 59), -- Tribal Style; C. Foy follows K. Ward.
        (10767, 1365, 72),
        (10768, 1365, 58),
        (10769, 1365, 58),
        (10770, 1365, 58),
        (10711,   10, 59), -- Turkey March Normal.
        (10778, 1368, 53), -- Unlikely Crazy.
        (10712,   34, 59), -- Winter Easy.
        (10715,  127, 59)  -- Dance Vibrations Easy.
    UNION ALL
    SELECT 10794, 1372, stepmakerId FROM stepmaker WHERE internalTitle = 'J. BOLT' COLLATE NOCASE
)
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT x.chartId, x.stepmakerId,
       coalesce((SELECT max(cs.sortOrder) FROM chartStepmaker cs WHERE cs.chartId = x.chartId), -1)
       + row_number() OVER (
           PARTITION BY x.chartId
           ORDER BY CASE WHEN (x.chartId, x.stepmakerId) = (10760, 72) THEN 0 ELSE x.stepmakerId END
       ),
       CASE WHEN (x.chartId, x.stepmakerId) = (10767, 72) THEN ' & ' ELSE '' END
FROM additions x JOIN chart c USING (chartId, songId) JOIN stepmaker s USING (stepmakerId)
WHERE 1
ON CONFLICT (chartId, stepmakerId) DO NOTHING;

UPDATE chartStepmaker AS cs SET stepmakerId = x.newId
FROM _audit22_stepmaker_fix x
WHERE (cs.chartId, cs.stepmakerId) = (x.chartId, x.oldId);

-- Take Me Back: K. Ward alone on Easy, and after J. Casarino on Crazy.
DELETE FROM chartStepmaker
WHERE (chartId, stepmakerId) = (3749, 69)
  AND EXISTS (SELECT 1 FROM chart WHERE (chartId, songId) = (3749, 273))
  AND EXISTS (SELECT 1 FROM chartStepmaker WHERE (chartId, stepmakerId) = (3749, 59));

INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM chart c JOIN stepmaker s ON s.stepmakerId = 69
WHERE (c.chartId, c.songId) = (3752, 273)
ON CONFLICT (chartId, stepmakerId) DO NOTHING;

UPDATE chartStepmaker AS s SET sortOrder = 1
FROM chart c
WHERE (c.chartId, c.songId) = (3752, 273)
  AND (s.chartId, s.stepmakerId, s.sortOrder) = (c.chartId, 59, 0)
  AND EXISTS (SELECT 1 FROM chartStepmaker WHERE (chartId, stepmakerId, sortOrder) = (3752, 69, 0));

INSERT INTO artist (artistId, internalTitle)
SELECT DISTINCT x.newArtistId, x.artist
FROM _audit22_music_credit x
WHERE x.newArtistId IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM artist a WHERE a.internalTitle = x.artist COLLATE NOCASE);

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT x.songId, a.artistId,
       coalesce((SELECT max(s.sortOrder) FROM songArtist s WHERE s.songId = x.songId), -1)
       + row_number() OVER (PARTITION BY x.songId ORDER BY a.artistId),
       x.prefix
FROM _audit22_music_credit x JOIN artist a ON a.internalTitle = x.artist COLLATE NOCASE
WHERE x.oldArtistId IS NULL
AND NOT EXISTS (
    SELECT 1 FROM songArtist s WHERE (s.songId, s.artistId) = (x.songId, a.artistId)
);

UPDATE songArtist AS s SET artistId = a.artistId
FROM _audit22_music_credit x JOIN artist a ON a.internalTitle = x.artist COLLATE NOCASE
WHERE (s.songId, s.artistId) = (x.songId, x.oldArtistId);

WITH returning_charts(songId, chartId) AS (
    VALUES (16, 104), (16, 105), (16, 106), (16, 107), (16, 3145), (16, 3148), (16, 3149)
), events(chartId, versionId, operation, description) AS (
    SELECT chartId, versionId, 'INSERT', description FROM _audit22_new_chart
    UNION ALL
    SELECT chartId, cutoffVersionId, 'DELETE', NULL
    FROM _audit22_new_chart WHERE cutoffVersionId IS NOT NULL
    UNION ALL
    SELECT chartId, versionId, operation, description FROM _audit22_chart_appearance
    UNION ALL
    SELECT chartId, cutoffVersionId, 'DELETE', NULL
    FROM _audit22_chart_appearance WHERE cutoffVersionId IS NOT NULL
    UNION ALL
    SELECT c.chartId, x.versionId, x.operation, NULL
    FROM returning_charts JOIN chart c USING (songId, chartId)
    JOIN _audit22_song_return x USING (songId)
)
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT x.chartId, x.versionId, o.operationId, x.description
FROM events x JOIN operation o ON o.internalTitle = x.operation
WHERE 1
ON CONFLICT (chartId, versionId) DO NOTHING;

-- Update the original Robotix course note when that edition of 22 was applied.
UPDATE chartVersion AS e
SET internalDescription = x.description
FROM _audit22_new_chart x
WHERE (x.chartId, x.songId) = (11489, 1425)
  AND (e.chartId, e.versionId) = (x.chartId, x.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
  AND e.internalDescription = 'From "The Trinity", stage 3';

-- Restoring earlier appearances changes what the later Infinity events represent.
WITH fixes(chartId, songId, patch, oldOperation, newOperation, description) AS (
    VALUES
        (3190,  41, 'v1.09', 'CROSS',  'REVIVE', NULL),
        (5013, 431, 'v1.10', 'CROSS',  'REVIVE', NULL),
        (2484, 431, 'v1.10', 'CROSS',  'REVIVE', NULL),
        (3859, 559, 'v1.03', 'INSERT', 'REVIVE', NULL),
        (3969, 276, 'v1.09', 'INSERT', 'EXISTS', 'Available for normal play.'),
        (3971, 276, 'v1.09', 'INSERT', 'EXISTS', 'Available for normal play.'),
        (3970, 276, 'v1.09', 'INSERT', 'UPDATE', 'Routine rerated to R15.'),
        (3763, 209, 'v1.09', 'INSERT', 'UPDATE', 'First confirmed availability as a separately selectable chart.')
)
UPDATE chartVersion AS e
SET operationId = new.operationId,
    internalDescription = coalesce(coalesce(nullif(e.internalDescription, '') || char(10), '')
                                   || x.description, e.internalDescription)
FROM fixes x JOIN chart c USING (chartId, songId)
JOIN _audit22_version v USING (patch)
JOIN operation old ON old.internalTitle = x.oldOperation
JOIN operation new ON new.internalTitle = x.newOperation
WHERE (e.chartId, e.versionId) = (c.chartId, v.versionId)
  AND e.operationId = old.operationId;

-- Drop only the later crossover when the restored crossover supplies availability.
WITH RECURSIVE earlier(chartId, restoredVersionId, redundantVersionId, versionId) AS (
    SELECT x.chartId, x.versionId, v.versionId, v.parentVersionId
    FROM _audit22_chart_appearance x JOIN version v ON v.versionId = x.redundantCrossVersionId
    UNION
    SELECT x.chartId, x.restoredVersionId, x.redundantVersionId, v.parentVersionId
    FROM earlier x JOIN version v USING (versionId)
    WHERE NOT EXISTS (
        SELECT 1 FROM chartVersion e JOIN operation o USING (operationId)
        WHERE (e.chartId, e.versionId) = (x.chartId, x.versionId)
          AND o.internalTitle <> 'UPDATE'
    )
)
DELETE FROM chartVersion
WHERE operationId = (SELECT operationId FROM operation WHERE internalTitle = 'CROSS')
AND (chartId, versionId) IN (
    SELECT x.chartId, x.redundantVersionId
    FROM earlier x JOIN chartVersion e USING (chartId, versionId)
    JOIN operation o USING (operationId)
    WHERE x.versionId = x.restoredVersionId AND o.internalTitle = 'CROSS'
);

-- On an upgraded database, refill the old Robotix rating slot if it is free.
-- A fresh database allocates the same ID in the regular order below.
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT 55139, chartId, modeId, difficultyId
FROM _audit22_rating
WHERE (chartId, modeId, difficultyId) = (11489, 1, 11)
  AND (SELECT max(chartRatingId) FROM chartRating) > 55139
ON CONFLICT DO NOTHING;

-- Count the withdrawn Baroque Virus rating slot without inserting it.
WITH last_id(id) AS (
    SELECT max(chartRatingId) FROM chartRating
), slots(chartId, modeId, difficultyId, allocationOrder) AS (
    SELECT x.chartId, x.modeId, x.difficultyId, min(x.allocationOrder)
    FROM _audit22_rating x
    WHERE NOT EXISTS (
        SELECT 1 FROM chartRating r
        WHERE (r.chartId, r.modeId, r.difficultyId) = (x.chartId, x.modeId, x.difficultyId)
    )
    GROUP BY x.chartId, x.modeId, x.difficultyId
    UNION ALL
    SELECT 11401, NULL, NULL, 11401 FROM last_id WHERE id < 55005
), numbered AS (
    SELECT id + row_number() OVER (ORDER BY allocationOrder, chartId, modeId, difficultyId) AS chartRatingId,
           chartId, modeId, difficultyId
    FROM slots CROSS JOIN last_id
)
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT chartRatingId, chartId, modeId, difficultyId FROM numbered WHERE modeId IS NOT NULL;

WITH events(chartRatingId, chartId, versionId) AS (
    SELECT r.chartRatingId, x.chartId, x.versionId
    FROM _audit22_rating x JOIN chartRating r USING (chartId, modeId, difficultyId)
    UNION ALL
    SELECT e.chartRatingId, x.chartId, x.newVersionId
    FROM _audit22_rating_move x JOIN chartRatingVersion e
        ON (e.chartId, e.versionId) = (x.chartId, x.oldVersionId)
)
INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT chartRatingId, chartId, versionId FROM events
WHERE 1
ON CONFLICT (chartId, versionId) DO UPDATE SET chartRatingId = excluded.chartRatingId
WHERE chartRatingVersion.chartRatingId <> excluded.chartRatingId;

DELETE FROM chartRatingVersion
WHERE (chartId, versionId) IN (SELECT chartId, oldVersionId FROM _audit22_rating_move);

-- Move It Groove It keeps the v1.09 R16 in Infinity v1.10.
DELETE FROM chartRatingVersion
WHERE (chartId, chartRatingId, versionId) IN (
    SELECT c.chartId, 53681, v.versionId
    FROM chart c JOIN _audit22_version v ON v.patch = 'v1.10'
    WHERE (c.chartId, c.songId) = (3724, 549)
);

CREATE TEMP VIEW _audit22_label AS
WITH fixes(chartId, songId, patch, labelTitle, operation, allocationOrder) AS (
    VALUES
        (  21,   4, 'r12',   'GAUNTLET',    'INSERT', 11406), -- Party course; CRAZY comes from the appearance.
        (  21,   4, 'v1.03', 'CRAZY',       'DELETE', 11406),
        (  21,   4, 'v1.03', 'GAUNTLET',    'DELETE', 11406),
        (2314, 396, 'r12',   'GAUNTLET',    'INSERT', 11418), -- Pop Style; CRAZY comes from the appearance.
        (3563, 405, 'v1.06', 'ANOTHER',     'INSERT', 11439), -- Guitar Man; CRAZY/NIGHTMARE come from the appearances.
        (3562, 405, 'v1.06', 'ANOTHER',     'INSERT', 11439),
        (3593, 195, 'v1.09', 'HIDDEN',      'DELETE', 11439), -- Like A Man is available for normal play.
        (2484, 431, 'r12',   'GAUNTLET',    'INSERT', 11444), -- Party stage 4; CRAZY comes from the appearance.
        (2484, 431, 'v1.03', 'CRAZY',       'DELETE', 11444),
        (2484, 431, 'v1.03', 'GAUNTLET',    'DELETE', 11444),
        (4267, 600, 'v1.03', 'UNLOCK REQUIRED', 'INSERT', 11458), -- Match #4268's unlock span.
        (4269, 600, 'v1.03', 'UNLOCK REQUIRED', 'INSERT', 11458),
        (4270, 600, 'v1.03', 'UNLOCK REQUIRED', 'INSERT', 11458),
        (4267, 600, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11458),
        (4269, 600, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11458),
        (4270, 600, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11458),
        ( 214,  31, 'r12',   'GAUNTLET',    'INSERT', 11468), -- Party stage 1; CRAZY comes from the appearance.
        (4993,   2, 'v1.10', 'FREESTYLE',   'INSERT', NULL), -- Rolling Christmas D6 reuses label association 40983.
        ( 205,  30, 'v1.03', 'NIGHTMARE',   'INSERT', 11518), -- Infinity's Another Nightmare keeps ANOTHER.
        ( 782, 126, 'r12',   'GAUNTLET',    'INSERT', 11518), -- Pop Style; CRAZY comes from the appearance.
        (3908, 269, 'v1.03', 'UNLOCK REQUIRED', 'INSERT', 11522),
        (3908, 269, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11522),
        ( 797, 128, 'r12',   'GAUNTLET',        'INSERT', 11531), -- Pop Style stage 4.
        ( 797, 128, 'v1.03', 'GAUNTLET',        'DELETE', 11531),
        (4215, 588, 'v1.03', 'UNLOCK REQUIRED', 'INSERT', 11535),
        (4215, 588, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11535),
        (4261, 598, 'r14',   'GAUNTLET', 'INSERT', 11540),
        (4273, 602, 'r14',   'GAUNTLET', 'INSERT', 11540),
        (4274, 603, 'r12',   'GAUNTLET', 'INSERT', 11540),
        (4261, 598, 'v1.03', 'CRAZY',    'DELETE', 11540),
        (4273, 602, 'v1.03', 'CRAZY',    'DELETE', 11540),
        ( 235,  35, 'R5',    'HALF-DOUBLE', 'INSERT', NULL),
        ( 235,  35, 'v1.03', 'HALF-DOUBLE', 'DELETE', NULL),
        ( 785, 127, 'r12',   'GAUNTLET', 'INSERT', 11551), -- Pop Style stage 1; CRAZY comes from the appearance.
        ( 785, 127, 'v1.03', 'GAUNTLET', 'DELETE', 11551),
        (5017,  15, 'r6',    'EASY',      'DELETE', NULL),
        (5018,  15, 'r6',    'NORMAL',    'DELETE', NULL),
        (5020,  15, 'r6',    'NIGHTMARE', 'DELETE', NULL),
        (3969, 276, 'v1.06', 'UNLOCK REQUIRED', 'INSERT', 11555),
        (3969, 276, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11555),
        (3971, 276, 'v1.06', 'UNLOCK REQUIRED', 'INSERT', 11555),
        (3971, 276, 'v1.09', 'UNLOCK REQUIRED', 'DELETE', 11555),
        (4284, 606, 'r12',   'GAUNTLET', 'INSERT', 11555), -- Exclusives stage 3.
        (4284, 606, 'v1.03', 'GAUNTLET', 'DELETE', 11555),
        ( 199,  29, 'r12',   'GAUNTLET', 'INSERT', 11559), -- Party stage 3.
        ( 199,  29, 'v1.03', 'GAUNTLET', 'DELETE', 11559),
        ( 199,  29, 'v1.03', 'CRAZY',    'DELETE', 11559),
        (3763, 209, 'r14',   'GAUNTLET', 'INSERT', 11559), -- Reuse the existing course association.
        (3763, 209, 'v1.09', 'CRAZY',    'DELETE', 11559)
), unlock_charts(chartId, songId, allocationOrder) AS (
    VALUES
        (4032, 575, 11498), (4033, 575, 11498), (4034, 575, 11498),
        (4035, 575, 11498), (4036, 575, 11498), (4037, 575, 11498),
        (3979, 571, 11501), (3980, 571, 11501), (3981, 571, 11501), (3982, 571, 11501),
        (3983, 571, 11501), (3984, 571, 11501), (3985, 571, 11501),
        (4067, 578, 11550), (4068, 578, 11550), (4069, 578, 11550),
        (4070, 578, 11550), (4071, 578, 11550), (4072, 578, 11550),
        (3847, 558, 11551), (3848, 558, 11551), (3849, 558, 11551),
        (3850, 558, 11551), (3851, 558, 11551), (3852, 558, 11551)
), unlock_events(patch, operation) AS (
    VALUES ('r14', 'INSERT'), ('v1.03', 'DELETE')
), pro_unlock_charts(chartId, songId, firstPatch, allocationOrder) AS (
    VALUES
        (11088, 1388, 'Initial', 11531), (11089, 1388, 'Initial', 11531), (11090, 1388, 'Initial', 11531),
        (11091, 1388, 'Initial', 11531), (11092, 1388, 'Initial', 11531), (11093, 1388, 'Initial', 11531),
        (11094, 1388, 'R5', 11531),
        (3749, 273, 'Initial', 11531), (3750, 273, 'Initial', 11531), (3751, 273, 'Initial', 11531),
        (3752, 273, 'Initial', 11531), (3753, 273, 'Initial', 11531), (3754, 273, 'Initial', 11531),
        (3755, 273, 'R5', 11531),
        (3557, 108, 'Initial', 11551), (706, 108, 'Initial', 11551), (707, 108, 'Initial', 11551),
        (710, 108, 'Initial', 11551), (3558, 108, 'Initial', 11551), (713, 108, 'Initial', 11551),
        (10957, 108, 'Encore', 11551),
        (3766, 209, 'Encore', 11559), (3767, 209, 'Encore', 11559), (3768, 209, 'Encore', 11559),
        (3769, 209, 'Initial', 11559), (3770, 209, 'R5', 11559),
        (3771, 209, 'Initial', 11559), (3772, 209, 'Initial', 11559)
), labels(chartId, versionId, labelTitle, operation, allocationOrder) AS (
    SELECT c.chartId, v.versionId, x.labelTitle, x.operation, x.allocationOrder
    FROM fixes x JOIN chart c USING (chartId, songId)
    JOIN _audit22_version v USING (patch)
    UNION ALL
    SELECT c.chartId, v.versionId, 'UNLOCK REQUIRED', e.operation, x.allocationOrder
    FROM unlock_charts x JOIN chart c USING (chartId, songId)
    CROSS JOIN unlock_events e
    JOIN _audit22_version v USING (patch)
    UNION ALL
    SELECT c.chartId, v.versionId, 'UNLOCK REQUIRED', 'INSERT', x.allocationOrder
    FROM pro_unlock_charts x JOIN chart c USING (chartId, songId)
    JOIN _audit22_version v ON v.patch = x.firstPatch
    UNION ALL
    SELECT c.chartId, v.versionId, 'UNLOCK REQUIRED', 'DELETE', x.allocationOrder
    FROM pro_unlock_charts x JOIN chart c USING (chartId, songId)
    JOIN _audit22_version v ON v.patch = 'r6'
    UNION ALL
    SELECT chartId, versionId, role, 'INSERT', allocationOrder FROM _audit22_new_chart
    UNION ALL
    SELECT chartId, versionId, courseLabel, 'INSERT', allocationOrder FROM _audit22_new_chart
    UNION ALL
    SELECT chartId, versionId, role, 'INSERT', allocationOrder FROM _audit22_chart_appearance
)
SELECT x.chartId, x.versionId, l.labelId, x.operation, x.allocationOrder
FROM labels x JOIN label l ON l.internalTitle = x.labelTitle;

-- Restore the two original Robotix label IDs on upgrades if they are free.
WITH original(chartLabelId, labelTitle) AS (
    VALUES (45652, 'CRAZY'), (45653, 'GAUNTLET')
)
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT o.chartLabelId, x.chartId, x.labelId
FROM original o JOIN label l ON l.internalTitle = o.labelTitle
JOIN _audit22_label x USING (labelId)
WHERE x.chartId = 11489 AND x.operation = 'INSERT'
  AND (SELECT max(chartLabelId) FROM chartLabel) > o.chartLabelId
ON CONFLICT DO NOTHING;

WITH last_id(id) AS (
    SELECT max(chartLabelId) FROM chartLabel
), reserved(chartLabelId, chartId, allocationOrder) AS (
    SELECT chartLabelId, chartId, allocationOrder FROM _audit22_withdrawn_train_label
    WHERE allocationOrder IS NOT NULL
    UNION ALL
    SELECT 45514, 11401, 11401
), slots(chartId, labelId, allocationOrder) AS (
    SELECT x.chartId, x.labelId, min(x.allocationOrder)
    FROM _audit22_label x
    WHERE x.operation = 'INSERT'
      AND NOT EXISTS (SELECT 1 FROM chartLabel l WHERE (l.chartId, l.labelId) = (x.chartId, x.labelId))
    GROUP BY x.chartId, x.labelId
    UNION ALL
    SELECT chartId, NULL, allocationOrder
    FROM reserved CROSS JOIN last_id WHERE chartLabelId > id
), numbered AS (
    SELECT id + row_number() OVER (ORDER BY allocationOrder, chartId, labelId) AS chartLabelId, chartId, labelId
    FROM slots CROSS JOIN last_id
)
INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT chartLabelId, chartId, labelId FROM numbered WHERE labelId IS NOT NULL;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId)
SELECT l.chartLabelId, x.versionId, o.operationId
FROM _audit22_label x JOIN chartLabel l USING (chartId, labelId)
JOIN operation o ON o.internalTitle = x.operation
WHERE 1
ON CONFLICT (chartLabelId, versionId) DO NOTHING;

-- Replace the incorrect Infinity Freestyle role without changing earlier versions.
UPDATE chartLabelVersion AS e
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
FROM chartLabel l JOIN chart c USING (chartId) JOIN label n USING (labelId)
JOIN _audit22_version v ON v.patch = 'v1.03'
WHERE (c.chartId, c.songId) = (205, 30) AND n.internalTitle = 'FREESTYLE'
  AND (e.chartLabelId, e.versionId) = (l.chartLabelId, v.versionId)
  AND e.operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT');

DROP VIEW _audit22_label;
DROP VIEW _audit22_music_credit;
DROP VIEW _audit22_stepmaker_fix;
DROP VIEW _audit22_rating;
DROP VIEW _audit22_chart_appearance;
DROP TABLE _audit22_new_chart;
DROP VIEW _audit22_label_move;
DROP VIEW _audit22_rating_move;
DROP TABLE _audit22_move;
DROP VIEW _audit22_song_return;
DROP VIEW _audit22_withdrawn_train_label;
DROP VIEW _audit22_version;

COMMIT;
