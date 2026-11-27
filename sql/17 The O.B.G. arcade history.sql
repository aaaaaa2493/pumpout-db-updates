-- Iteration 17: restore the original 3rd O.B.G. arcade catalog (3.04).
-- Release catalog and stage selection:
-- https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-The_3rd_Dance_Floor-/수록곡
-- Chart archive: https://web.archive.org/web/20080412070401id_/http://www.stageclear.net:80/data_3rd.htm
-- Another Truth Easy: https://web.archive.org/web/20041224131805id_/http://www.stageclear.net:80/step/3rd/Easy/truth.gif
-- BanYa Hard Mix Remix Crazy: https://youtu.be/uCRpUpQmUyU
-- Apply once after 16: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _obg_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
WITH releases(key, mixTitle) AS (
    VALUES
        ('OBG', '3rd O.B.G'),
        ('SE',  'The O.B.G / Season Evolution')
)
INSERT INTO _obg_version
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

-- 3rd Easy has a different opening pattern from the existing early Easy.
CREATE TEMP TABLE _obg_new_chart AS
SELECT s.songId, (SELECT max(chartId) + 1 FROM chart) AS chartId
FROM song s JOIN songGameIdentifier g USING (songId)
WHERE g.gameIdentifier = '112' AND s.internalTitle = 'Another Truth';

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _obg_new_chart;

-- No source names a stepmaker for this pattern.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _obg_new_chart c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

-- Reuse the existing 3rd Hard candidate and surviving Double line. The chart
-- archive establishes the slots, but full note identity is not verified.
CREATE TEMP TABLE _obg_chart_fix AS
WITH fixes(code, chartId, modeTitle, level, seLevel) AS (
    VALUES
        ('112',   154, 'Double', '05', NULL),
        ('112', 10670, 'Single', '05', NULL),
        ('205',    91, 'Single', '08', NULL),
        ('205',    92, 'Single', '08', NULL),
        ('205',    95, 'Double', '08', NULL),
        ('312',  3129, 'Single', NULL, NULL),
        ('316', 10545, 'Double', '05', '06'),
        ('327', 10685, 'Single', '06', NULL)
)
SELECT f.*
FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

-- #154 was active in 2nd. Caution Hard had no active parent event.
DELETE FROM chartVersion
WHERE versionId = (SELECT versionId FROM _obg_version WHERE key = 'OBG')
  AND chartId IN (SELECT chartId FROM _obg_chart_fix WHERE chartId IN (154, 3129));

CREATE TEMP VIEW _obg_chart_window AS
SELECT chartId, 'EASY' AS labelTitle FROM _obg_new_chart
UNION ALL
SELECT chartId, CASE code WHEN '327' THEN 'CRAZY' ELSE 'HARD' END
FROM _obg_chart_fix WHERE chartId IN (10670, 10685);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _obg_chart_window c CROSS JOIN _obg_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'OBG' THEN 'INSERT' ELSE 'DELETE' END;

CREATE TEMP VIEW _obg_ratings AS
SELECT chartId, 'Single' AS modeTitle, '03' AS level, v.versionId
FROM _obg_new_chart JOIN _obg_version v ON v.key = 'OBG'
UNION ALL
SELECT chartId, modeTitle, level, v.versionId
FROM _obg_chart_fix JOIN _obg_version v ON v.key = 'OBG' WHERE level IS NOT NULL
UNION ALL
SELECT chartId, modeTitle, seLevel, v.versionId
FROM _obg_chart_fix JOIN _obg_version v ON v.key = 'SE' WHERE seLevel IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY r.chartId, d.difficultyId), r.chartId, m.modeId, d.difficultyId
FROM _obg_ratings r JOIN mode m ON m.internalTitle = r.modeTitle
JOIN difficulty d ON d.internalTitle = r.level
WHERE r.chartId IN (SELECT chartId FROM _obg_new_chart)
   OR (r.chartId IN (10670, 10545) AND r.versionId = (SELECT versionId FROM _obg_version WHERE key = 'OBG'));

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT cr.chartRatingId, r.chartId, r.versionId
FROM _obg_ratings r JOIN mode m ON m.internalTitle = r.modeTitle
JOIN difficulty d ON d.internalTitle = r.level
JOIN chartRating cr ON cr.chartId = r.chartId AND cr.modeId = m.modeId AND cr.difficultyId = d.difficultyId
ON CONFLICT (chartId, versionId) DO UPDATE SET chartRatingId = excluded.chartRatingId;

-- The 3rd menu calls the basic Single mode Easy; SE uses Normal.
CREATE TEMP TABLE _obg_tag_fix AS
WITH replacements(code, chartId, oldLabel, newLabel) AS (
    VALUES
        ('304',  5578, 'NORMAL',    'EASY'),
        ('306',  2529, 'NORMAL',    'EASY'),
        ('307',  2541, 'NORMAL',    'EASY'),
        ('308',  2550, 'NORMAL',    'EASY'),
        ('312',   128, 'NORMAL',    'EASY'),
        ('313', 10057, 'NORMAL',    'EASY'),
        ('313', 10055, 'FREESTYLE', 'DOUBLE')
)
SELECT r.*
FROM replacements r JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = r.code;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT lv.chartLabelId, se.versionId, lv.operationId, lv.internalDescription
FROM _obg_tag_fix f JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.oldLabel
JOIN chartLabelVersion lv USING (chartLabelId)
JOIN _obg_version obg ON obg.key = 'OBG' AND obg.versionId = lv.versionId
JOIN _obg_version se ON se.key = 'SE'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabelVersion n WHERE n.chartLabelId = lv.chartLabelId AND n.versionId = se.versionId
);

DELETE FROM chartLabelVersion
WHERE versionId = (SELECT versionId FROM _obg_version WHERE key = 'OBG')
  AND chartLabelId IN (
      SELECT cl.chartLabelId FROM _obg_tag_fix f JOIN chartLabel cl USING (chartId)
      JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.oldLabel
  );

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) + 1 FROM chartLabel), c.chartId, l.labelId
FROM _obg_new_chart c JOIN label l ON l.internalTitle = 'EASY';

CREATE TEMP VIEW _obg_tags AS
SELECT c.chartId, c.labelTitle, v.versionId,
       CASE v.key WHEN 'OBG' THEN 'INSERT' ELSE 'DELETE' END AS operationTitle
FROM _obg_chart_window c CROSS JOIN _obg_version v
UNION ALL
SELECT f.chartId, f.newLabel, v.versionId, CASE v.key WHEN 'OBG' THEN 'INSERT' ELSE 'DELETE' END
FROM _obg_tag_fix f CROSS JOIN _obg_version v WHERE f.newLabel = 'EASY'
UNION ALL
SELECT c.chartId, 'DOUBLE', obg.versionId, 'INSERT'
FROM chart c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
JOIN chartLabelVersion lv USING (chartLabelId) JOIN operation o USING (operationId)
JOIN _obg_version se ON se.key = 'SE' AND se.versionId = lv.versionId
JOIN _obg_version obg ON obg.key = 'OBG'
WHERE l.internalTitle = 'DOUBLE' AND o.internalTitle = 'INSERT'
  AND c.chartId IN (126, 130, 154, 58, 67, 74, 79, 95, 2532, 2542, 2551, 2569,
                    10055, 10545, 10548, 10553, 10600);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _obg_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN operation o ON o.internalTitle = t.operationTitle;

-- Naissance replaces Final Audition 2 along this route in the original O.B.G.
CREATE TEMP TABLE _obg_naissance AS
WITH notes(chartId, description) AS (
    VALUES
        (63, 'Appears instead of Final Audition 2 on Stage 3 after playing Pumping Up on Hard.'),
        (65, 'Appears instead of Final Audition 2 on Stage 3 after playing Pumping Up on Hard. Select the Crazy pattern with the mode command.'),
        (67, 'Appears instead of Final Audition 2 on Stage 3 after playing Midnight Blue or Close Your Eyes on Double.')
)
SELECT n.* FROM notes n JOIN chart c USING (chartId)
JOIN songGameIdentifier g USING (songId) WHERE g.gameIdentifier = '302';

UPDATE chartVersion
SET internalDescription = (SELECT n.description FROM _obg_naissance n WHERE n.chartId = chartVersion.chartId)
WHERE versionId = (SELECT versionId FROM _obg_version WHERE key = 'OBG')
  AND chartId IN (SELECT chartId FROM _obg_naissance);

-- SE has its own selection rules; clear the inherited route descriptions.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT n.chartId, v.versionId, o.operationId, NULL
FROM _obg_naissance n JOIN _obg_version v ON v.key = 'SE'
JOIN operation o ON o.internalTitle = 'EXISTS';

WITH titles(code, languageTitle) AS (
    VALUES
        ('225', 'English'),
        ('225', 'Korean'),
        ('304', 'English'),
        ('304', 'Korean'),
        ('305', 'English'),
        ('305', 'Korean'),
        ('318', 'Korean')
)
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM titles x JOIN songGameIdentifier g ON g.gameIdentifier = x.code
JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = x.languageTitle
JOIN _obg_version se ON se.key = 'SE' AND se.versionId = t.versionId
JOIN _obg_version v ON v.key = 'OBG';

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _obg_version se ON se.key = 'SE' AND se.versionId = b.versionId
JOIN _obg_version v ON v.key = 'OBG'
WHERE g.gameIdentifier IN ('304', '305');

-- Reuse the available server cards as fallbacks, not verified 3rd artwork.
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, cv.operationId, cv.internalDescription
FROM songGameIdentifier g JOIN songCard c USING (songId) JOIN songCardVersion cv USING (songCardId)
JOIN _obg_version se ON se.key = 'SE' AND se.versionId = cv.versionId
JOIN _obg_version v ON v.key = 'OBG'
WHERE (g.gameIdentifier = '304' AND c.path = '/img/card/304-revive.png')
   OR (g.gameIdentifier = '305' AND c.path = '/img/card/305-revive.png');

DROP TABLE _obg_naissance;
DROP VIEW _obg_tags;
DROP TABLE _obg_tag_fix;
DROP VIEW _obg_ratings;
DROP VIEW _obg_chart_window;
DROP TABLE _obg_chart_fix;
DROP TABLE _obg_new_chart;
DROP TABLE _obg_version;

COMMIT;
