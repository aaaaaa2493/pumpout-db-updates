-- Iteration 18: restore the original arcade 2nd Dance Floor catalog.
-- Release catalog and stage rules: https://yuuto.kr/w/펌프_잇_업_The_2nd_Dance_Floor/수록곡
-- Arcade menus (Fever E3, Com'Back H6, Double 5, Remix Single 5): https://youtu.be/XcR-sG15rUA
-- Uhm Jung Hwa Remix Double 5: https://youtu.be/MbSiDYE2Vx0
-- Early chart archive: https://web.archive.org/web/20080410222100id_/http://www.stageclear.net:80/data_2nd.htm
-- Another Truth Double: https://web.archive.org/web/20041224150159id_/http://www.stageclear.net:80/step/2nd/Double/truth.gif
-- Apply once after 17: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _second_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
WITH releases(key, mixTitle) AS (
    VALUES
        ('2nd', '2nd Ultimate Remix'),
        ('OBG', '3rd O.B.G')
)
INSERT INTO _second_version
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

-- The archived 2nd Double differs from the surviving 3rd Double.
-- The Perfect Collection alternate has not been identified as this pattern.
CREATE TEMP TABLE _second_early_double AS
SELECT s.songId, (SELECT max(chartId) + 1 FROM chart) AS chartId
FROM song s JOIN songGameIdentifier g USING (songId)
WHERE g.gameIdentifier = '112' AND s.internalTitle = 'Another Truth';

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _second_early_double;

-- No source names a stepmaker for the early pattern.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _second_early_double c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

-- Fever's Easy slot is confirmed. Reuse the Collection line as the working
-- candidate; its exact note identity with 2nd and the separate Extra line is unverified.
CREATE TEMP TABLE _second_chart_fix AS
WITH fixes(code, chartId, modeTitle, level, obgLevel, newRating) AS (
    VALUES
        ('112',   154, 'Double', NULL, NULL, 0),
        ('211', 10593, 'Double', '05', '04', 1),
        ('212',   137, 'Single', '06', NULL, 0),
        ('214', 10674, 'Single', '03', NULL, 0),
        ('220', 10677, 'Double', '05', '04', 1),
        ('220', 10678, 'Single', '05', '04', 1)
)
SELECT f.*
FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

CREATE TEMP VIEW _second_chart_window AS
SELECT chartId, 'INSERT' AS secondOp, 'DELETE' AS obgOp FROM _second_early_double
UNION ALL
SELECT chartId, 'INSERT', 'DELETE' FROM _second_chart_fix WHERE code = '214'
UNION ALL
SELECT chartId, 'DELETE', 'REVIVE' FROM _second_chart_fix WHERE code = '112';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _second_chart_window c CROSS JOIN _second_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN '2nd' THEN c.secondOp ELSE c.obgOp END;

CREATE TEMP VIEW _second_ratings AS
SELECT c.chartId, 'Double' AS modeTitle, '05' AS level, v.versionId, 1 AS newRating
FROM _second_early_double c JOIN _second_version v ON v.key = '2nd'
UNION ALL
SELECT f.chartId, f.modeTitle, f.level, v.versionId, f.newRating
FROM _second_chart_fix f JOIN _second_version v ON v.key = '2nd' WHERE f.level IS NOT NULL
UNION ALL
SELECT f.chartId, f.modeTitle, f.obgLevel, v.versionId, 0
FROM _second_chart_fix f JOIN _second_version v ON v.key = 'OBG' WHERE f.obgLevel IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY r.chartId), r.chartId, m.modeId, d.difficultyId
FROM _second_ratings r JOIN mode m ON m.internalTitle = r.modeTitle
JOIN difficulty d ON d.internalTitle = r.level
WHERE r.newRating;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT cr.chartRatingId, r.chartId, r.versionId
FROM _second_ratings r JOIN mode m ON m.internalTitle = r.modeTitle
JOIN difficulty d ON d.internalTitle = r.level
JOIN chartRating cr ON cr.chartId = r.chartId AND cr.modeId = m.modeId AND cr.difficultyId = d.difficultyId
ON CONFLICT (chartId, versionId) DO UPDATE SET chartRatingId = excluded.chartRatingId;

-- Use the arcade's Easy and Double names. Remix Single and Double keep
-- their own modes without these ordinary Arcade labels.
CREATE TEMP VIEW _second_tags AS
WITH ordinary(code, chartId, labelTitle) AS (
    VALUES
        ('101',   103, 'DOUBLE'),
        ('102',   104, 'DOUBLE'),
        ('109',   152, 'DOUBLE'),
        ('112',   158, 'EASY'),
        ('201', 10538, 'DOUBLE'),
        ('202', 10167, 'DOUBLE'),
        ('203', 10219, 'DOUBLE'),
        ('204',    88, 'DOUBLE'),
        ('204',  3132, 'EASY'),
        ('205', 10222, 'DOUBLE'),
        ('207', 10403, 'DOUBLE'),
        ('208', 10052, 'DOUBLE'),
        ('208', 10053, 'EASY'),
        ('211', 10593, 'DOUBLE'),
        ('213',   142, 'DOUBLE'),
        ('214', 10405, 'DOUBLE'),
        ('214', 10674, 'EASY'),
        ('215', 10541, 'DOUBLE'),
        ('217', 10595, 'DOUBLE')
)
SELECT f.chartId, f.labelTitle FROM ordinary f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code
UNION ALL
SELECT chartId, 'DOUBLE' FROM _second_early_double;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY t.chartId, l.labelId), t.chartId, l.labelId
FROM _second_tags t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _second_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
CROSS JOIN _second_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN '2nd' THEN 'INSERT' ELSE 'DELETE' END;

-- Restore the previously inherited labels at the O.B.G. boundary.
WITH replaced(chartId, labelTitle) AS (
    VALUES
        (158,   'NORMAL'),
        (3132,  'NORMAL'),
        (10052, 'FREESTYLE'),
        (10053, 'NORMAL')
)
INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM replaced t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
CROSS JOIN _second_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN '2nd' THEN 'DELETE' ELSE 'INSERT' END
ON CONFLICT (chartLabelId, versionId) DO UPDATE SET operationId = excluded.operationId;

-- The Stage 3 Final Audition alternative is for Hard, not Double.
UPDATE chartVersion
SET internalDescription = 'Unlock condition: Earn 100 S ranks on Koul.'
WHERE versionId = (SELECT versionId FROM _second_version WHERE key = '2nd')
  AND chartId = 10222
  AND chartId IN (
      SELECT c.chartId FROM chart c JOIN songGameIdentifier g USING (songId) WHERE g.gameIdentifier = '205'
  );

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM songGameIdentifier g JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle IN ('English', 'Korean')
JOIN _second_version obg ON obg.key = 'OBG' AND obg.versionId = t.versionId
JOIN _second_version v ON v.key = '2nd'
WHERE g.gameIdentifier = '225';

DROP VIEW _second_tags;
DROP VIEW _second_ratings;
DROP VIEW _second_chart_window;
DROP TABLE _second_chart_fix;
DROP TABLE _second_early_double;
DROP TABLE _second_version;

COMMIT;
