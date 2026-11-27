-- Iteration 15: restore The Collection arcade history after 00–14.
-- Release catalog: https://yuuto.kr/w/펌프_잇_업_The_Collection/수록곡
-- Early ratings and appearances: https://web.archive.org/web/20060505231153id_/http://www.ph-online.net/html/ph_songlist1.html
-- Double menu (112 D5, 214 D6, 312 D4): https://youtu.be/t0-kHwYlUcg
-- Mode select and Hard menu: https://youtu.be/4Hb9d2S9iYM
-- Non Stop Remix: https://youtu.be/jXCJoNnmGJk
-- Apply once after 14: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _collection_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
WITH releases(key, mixTitle) AS (
    VALUES
        ('Collection', 'The Collection'),
        ('Perfect',    'The Perfect Collection')
)
INSERT INTO _collection_version
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _collection_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _collection_version t JOIN version v USING (versionId) WHERE t.key = 'Collection'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

-- 112 has one known Double slot in this release. Use the existing active
-- chart; the menu verifies D5, not an alternate pattern identity.
CREATE TEMP TABLE _collection_chart_fix AS
WITH fixes(code, chartId, modeTitle, level, perfectLevel, operationTitle) AS (
    VALUES
        ('112',   154, 'Double', '05', '07', NULL),
        ('212',   137, 'Single', '06', NULL, NULL),
        ('312',  3129, 'Single', NULL, NULL, 'DELETE')
)
SELECT f.*
FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _collection_chart_fix f JOIN _collection_version v ON v.key = 'Collection'
JOIN operation o ON o.internalTitle = f.operationTitle;

CREATE TEMP VIEW _collection_ratings AS
SELECT chartId, modeTitle, level, v.versionId
FROM _collection_chart_fix JOIN _collection_version v ON v.key = 'Collection'
WHERE level IS NOT NULL
UNION ALL
SELECT chartId, modeTitle, perfectLevel, v.versionId
FROM _collection_chart_fix JOIN _collection_version v ON v.key = 'Perfect'
WHERE perfectLevel IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY f.chartId, d.difficultyId), f.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, level FROM _collection_ratings) f
JOIN mode m ON m.internalTitle = f.modeTitle JOIN difficulty d ON d.internalTitle = f.level
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating c WHERE c.chartId = f.chartId AND c.modeId = m.modeId AND c.difficultyId = d.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, f.versionId
FROM _collection_ratings f JOIN mode m ON m.internalTitle = f.modeTitle
JOIN difficulty d ON d.internalTitle = f.level
JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

-- Move Fever's known early Normal slot back one release. The separate Extra
-- chart and the existing Extra boundary are left untouched.
CREATE TEMP VIEW _collection_fever_normal AS
SELECT c.chartId
FROM chart c JOIN songGameIdentifier g USING (songId)
JOIN chartVersion cv USING (chartId)
JOIN _collection_version v ON v.key = 'Perfect' AND v.versionId = cv.versionId
JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
WHERE g.gameIdentifier = '214' AND l.internalTitle = 'NORMAL';

UPDATE chartLabelVersion
SET versionId = (SELECT versionId FROM _collection_version WHERE key = 'Collection')
WHERE versionId = (SELECT versionId FROM _collection_version WHERE key = 'Perfect')
  AND chartLabelId IN (SELECT chartLabelId FROM chartLabel JOIN _collection_fever_normal USING (chartId));

UPDATE chartRatingVersion
SET versionId = (SELECT versionId FROM _collection_version WHERE key = 'Collection')
WHERE versionId = (SELECT versionId FROM _collection_version WHERE key = 'Perfect')
  AND chartId IN (SELECT chartId FROM _collection_fever_normal);

UPDATE chartVersion
SET versionId = (SELECT versionId FROM _collection_version WHERE key = 'Collection')
WHERE versionId = (SELECT versionId FROM _collection_version WHERE key = 'Perfect')
  AND chartId IN (SELECT chartId FROM _collection_fever_normal);

-- Normalize only ordinary Arcade slots. Keep the distinct Non Stop Remix modes.
CREATE TEMP TABLE _collection_active AS
WITH songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _collection_chain p USING (versionId) JOIN operation o USING (operationId)
), charts AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _collection_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT rv.chartId, r.modeId, row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _collection_chain p USING (versionId) JOIN chartRating r USING (chartRatingId)
)
SELECT c.chartId, m.internalTitle AS modeTitle
FROM chart c JOIN song s USING (songId) JOIN cut k USING (cutId)
JOIN songs sv ON sv.songId = c.songId AND sv.distance = 1 AND sv.operationTitle <> 'DELETE'
JOIN charts cv ON cv.chartId = c.chartId AND cv.distance = 1 AND cv.operationTitle <> 'DELETE'
LEFT JOIN ratings r ON r.chartId = c.chartId AND r.distance = 1 LEFT JOIN mode m USING (modeId)
WHERE k.internalTitle = 'Arcade';

CREATE TEMP TABLE _collection_old_tags AS
WITH tags AS (
    SELECT c.chartId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY c.chartId, cl.labelId ORDER BY p.depth) AS distance
    FROM _collection_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _collection_chain p USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT chartId, labelTitle FROM tags WHERE distance = 1 AND operationTitle <> 'DELETE';

CREATE TEMP VIEW _collection_tags AS
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle
FROM _collection_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT chartId, 'EASY', 'DELETE' FROM _collection_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT c.chartId, 'DOUBLE', 'INSERT' FROM _collection_active c WHERE c.modeTitle = 'Double'
  AND NOT EXISTS (SELECT 1 FROM _collection_old_tags t WHERE t.chartId = c.chartId AND t.labelTitle = 'DOUBLE')
UNION ALL
SELECT c.chartId, 'FREESTYLE', 'DELETE'
FROM _collection_active c JOIN _collection_old_tags t USING (chartId)
WHERE c.modeTitle = 'Double' AND t.labelTitle = 'FREESTYLE';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY t.chartId, l.labelId), t.chartId, l.labelId
FROM _collection_tags t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel c WHERE c.chartId = t.chartId AND c.labelId = l.labelId);

-- Perfect already has its own corresponding label events.
INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT c.chartLabelId, v.versionId, o.operationId, NULL
FROM _collection_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel c ON c.chartId = t.chartId AND c.labelId = l.labelId
JOIN _collection_version v ON v.key = 'Collection' JOIN operation o ON o.internalTitle = t.operationTitle;

WITH titles(code, languageTitle) AS (
    VALUES
        ('111', 'Korean'),
        ('225', 'English'),
        ('225', 'Korean'),
        ('304', 'English'),
        ('304', 'Korean'),
        ('305', 'English'),
        ('305', 'Korean'),
        ('318', 'Korean'),
        ('413', 'Korean'),
        ('414', 'Korean')
)
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM titles x JOIN songGameIdentifier g ON g.gameIdentifier = x.code
JOIN songTitleVersion t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = x.languageTitle
JOIN _collection_version p ON p.key = 'Perfect' AND p.versionId = t.versionId
JOIN _collection_version v ON v.key = 'Collection';

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _collection_version p ON p.key = 'Perfect' AND p.versionId = b.versionId
JOIN _collection_version v ON v.key = 'Collection'
WHERE g.gameIdentifier IN ('304', '305');

-- Reuse existing artwork; these files are not verified as original TC jackets.
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, cv.operationId, cv.internalDescription
FROM songGameIdentifier g JOIN songCard c USING (songId) JOIN songCardVersion cv USING (songCardId)
JOIN _collection_version p ON p.key = 'Perfect' AND p.versionId = cv.versionId
JOIN _collection_version v ON v.key = 'Collection'
WHERE (g.gameIdentifier = '304' AND c.path = '/img/card/304-revive.png')
   OR (g.gameIdentifier = '305' AND c.path = '/img/card/305-revive.png');

DROP VIEW _collection_tags;
DROP TABLE _collection_old_tags;
DROP TABLE _collection_active;
DROP VIEW _collection_fever_normal;
DROP VIEW _collection_ratings;
DROP TABLE _collection_chart_fix;
DROP TABLE _collection_chain;
DROP TABLE _collection_version;

COMMIT;
