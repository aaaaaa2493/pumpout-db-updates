-- Iteration 16: restore the Season Evolution arcade catalog after 00–15.
-- Release catalog: https://yuuto.kr/w/펌프_잇_업_The_O.B.G._-Season_Evolution-/수록곡
-- Season Evolution chart archive: https://web.archive.org/web/20080410170606id_/http://www.stageclear.net:80/data_3rdse.htm
-- Season Evolution 3.25 menus and ratings: https://youtu.be/acZTpynk_Fc
-- Crazy menu (205 and 408): https://youtu.be/FnJeiNkFrXQ, https://youtu.be/IabRBin5SAs
-- Kiss (142.67 on the title card): https://youtu.be/hEzh5HkJR6Q?t=24
-- Apply once after 15: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _se_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
WITH releases(key, mixTitle) AS (
    VALUES
        ('SE',         'The O.B.G / Season Evolution'),
        ('Collection', 'The Collection')
)
INSERT INTO _se_version
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _se_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _se_version t JOIN version v USING (versionId) WHERE t.key = 'SE'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

CREATE TEMP TABLE _se_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, koreanTitle TEXT NOT NULL,
    artistTitle TEXT NOT NULL, categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, cardPath TEXT NOT NULL
);
INSERT INTO _se_track VALUES
    ('408', 'Kiss', '키스', 'Country Kko Kko', 'K-POP', 142.67, '/img/card/408.png');

CREATE TEMP TABLE _se_song_ids AS
SELECT t.*, c.cutId, k.categoryId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _se_track t JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category k ON k.internalTitle = t.categoryTitle;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY artistTitle), artistTitle
FROM (SELECT DISTINCT artistTitle FROM _se_track);

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _se_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _se_song_ids t JOIN artist a ON a.internalTitle = t.artistTitle;

CREATE TEMP VIEW _se_new_events AS
SELECT versionId, CASE key WHEN 'SE' THEN 'INSERT' ELSE 'DELETE' END AS operationTitle
FROM _se_version;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, e.versionId, o.operationId, NULL
FROM _se_song_ids t CROSS JOIN _se_new_events e JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code),
       songId, code
FROM _se_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, e.versionId, o.operationId, NULL
FROM _se_song_ids t JOIN songGameIdentifier g USING (songId)
CROSS JOIN _se_new_events e JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _se_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, v.versionId
FROM _se_song_ids t JOIN songCategory c USING (songId) JOIN _se_version v ON v.key = 'SE';

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _se_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, v.versionId
FROM _se_song_ids t JOIN songBpm b USING (songId) JOIN _se_version v ON v.key = 'SE';

WITH titles(songId, languageTitle, title) AS (
    SELECT songId, 'English', title FROM _se_song_ids
    UNION ALL
    SELECT songId, 'Korean', koreanTitle FROM _se_song_ids
)
INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.songId, l.languageId),
       t.songId, l.languageId, t.title
FROM titles t JOIN language l ON l.internalTitle = t.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT n.songTitleId, t.songId, n.languageId, v.versionId
FROM _se_song_ids t JOIN songTitle n USING (songId) JOIN _se_version v ON v.key = 'SE';

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code), songId, cardPath, 0
FROM _se_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, e.versionId, o.operationId, NULL
FROM _se_song_ids t JOIN songCard c USING (songId)
CROSS JOIN _se_new_events e JOIN operation o ON o.internalTitle = e.operationTitle;

CREATE TEMP TABLE _se_chart_ids AS
WITH slots(code, slot, modeTitle, level, labelTitle) AS (
    VALUES
        ('408', 'N', 'Single', '04', 'NORMAL'),
        ('408', 'H', 'Single', '05', 'HARD'),
        ('408', 'C', 'Single', '05', 'CRAZY'),
        ('408', 'D', 'Double', '07', 'DOUBLE')
)
SELECT t.songId, s.*,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY s.code, s.slot) AS chartId
FROM slots s JOIN _se_song_ids t USING (code);

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _se_chart_ids;

-- No source names a stepmaker for these charts.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _se_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId, NULL
FROM _se_chart_ids c CROSS JOIN _se_new_events e JOIN operation o ON o.internalTitle = e.operationTitle;

-- Both songs were already active on the parent branch. Drop the false SE gap;
-- the existing Collection events remain in place.
DELETE FROM songVersion
WHERE versionId = (SELECT versionId FROM _se_version WHERE key = 'SE')
  AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
  AND songId IN (SELECT songId FROM songGameIdentifier WHERE gameIdentifier IN ('112', '205'));

-- The menus establish the slots and levels, not exact note identity. Use
-- the existing 112 lines continued in Collection and the O.B.G. 205 lines.
CREATE TEMP TABLE _se_chart_fix AS
WITH fixes(code, chartId, modeTitle, level, collectionLevel, seOp) AS (
    VALUES
        ('112',   154, 'Double', '05', NULL, 'REVIVE'),
        ('112',   158, 'Single', NULL, NULL, 'REVIVE'),
        ('112',   159, 'Single', NULL, NULL, 'REVIVE'),
        ('205',    91, 'Single', '08', '07', NULL),
        ('205',    92, 'Single', '08', '05', NULL),
        ('205',    95, 'Double', '08', '07', NULL),
        ('225', 10156, 'Single', '07', '06', NULL),
        ('302',    67, 'Double', '07', '06', NULL),
        ('312',  3129, 'Single', NULL, NULL, 'DELETE'),
        ('319', 10550, 'Single', '04', '03', NULL),
        ('323', 10684, 'Single', '05', '04', NULL),
        ('327', 10687, 'Single', '07', '06', NULL),
        ('413',  2564, 'Single', '06', '04', NULL),
        ('414',   118, 'Single', '03', '04', NULL),
        ('415', 10668, 'Single', '07', NULL, NULL)
)
SELECT f.*
FROM fixes f JOIN chart c USING (chartId)
JOIN songGameIdentifier g ON g.songId = c.songId AND g.gameIdentifier = f.code;

-- The 3rd Hard and Double still close in Collection; Crazy stays in play there.
UPDATE chartVersion
SET versionId = (SELECT versionId FROM _se_version WHERE key = 'Collection')
WHERE versionId = (SELECT versionId FROM _se_version WHERE key = 'SE')
  AND chartId IN (SELECT chartId FROM _se_chart_fix WHERE code = '205' AND chartId IN (91, 95));

DELETE FROM chartVersion
WHERE versionId = (SELECT versionId FROM _se_version WHERE key = 'SE')
  AND chartId IN (SELECT chartId FROM _se_chart_fix WHERE code = '205' AND chartId = 92);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _se_chart_fix f JOIN _se_version v ON v.key = 'SE'
JOIN operation o ON o.internalTitle = f.seOp;

CREATE TEMP VIEW _se_ratings AS
SELECT c.chartId, c.modeTitle, c.level, v.versionId
FROM _se_chart_ids c JOIN _se_version v ON v.key = 'SE'
UNION ALL
SELECT f.chartId, f.modeTitle, f.level, v.versionId
FROM _se_chart_fix f JOIN _se_version v ON v.key = 'SE' WHERE f.level IS NOT NULL
UNION ALL
SELECT f.chartId, f.modeTitle, f.collectionLevel, v.versionId
FROM _se_chart_fix f JOIN _se_version v ON v.key = 'Collection' WHERE f.collectionLevel IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY f.chartId, d.difficultyId), f.chartId, m.modeId, d.difficultyId
FROM (SELECT DISTINCT chartId, modeTitle, level FROM _se_ratings) f
JOIN mode m ON m.internalTitle = f.modeTitle JOIN difficulty d ON d.internalTitle = f.level
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = f.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId
);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, f.versionId
FROM _se_ratings f JOIN mode m ON m.internalTitle = f.modeTitle JOIN difficulty d ON d.internalTitle = f.level
JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId
ON CONFLICT (chartId, versionId) DO UPDATE SET chartRatingId = excluded.chartRatingId;

-- Match the Normal and Double names shown in the SE arcade menu.
CREATE TEMP TABLE _se_active AS
WITH songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _se_chain p USING (versionId) JOIN operation o USING (operationId)
), charts AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _se_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT rv.chartId, r.modeId, row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _se_chain p USING (versionId) JOIN chartRating r USING (chartRatingId)
)
SELECT c.chartId, m.internalTitle AS modeTitle
FROM chart c JOIN song s USING (songId) JOIN cut k USING (cutId)
JOIN songs sv ON sv.songId = c.songId AND sv.distance = 1 AND sv.operationTitle <> 'DELETE'
JOIN charts cv ON cv.chartId = c.chartId AND cv.distance = 1 AND cv.operationTitle <> 'DELETE'
JOIN ratings r ON r.chartId = c.chartId AND r.distance = 1 JOIN mode m USING (modeId)
WHERE k.internalTitle = 'Arcade' AND c.chartId NOT IN (SELECT chartId FROM _se_chart_ids);

CREATE TEMP TABLE _se_old_tags AS
WITH tags AS (
    SELECT c.chartId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY c.chartId, cl.labelId ORDER BY p.depth) AS distance
    FROM _se_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _se_chain p USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT chartId, labelTitle FROM tags WHERE distance = 1 AND operationTitle <> 'DELETE';

CREATE TEMP VIEW _se_tags AS
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle, 'SE' AS versionKey
FROM _se_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT chartId, 'EASY', 'DELETE', 'SE' FROM _se_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT c.chartId, 'DOUBLE', 'INSERT', 'SE' FROM _se_active c WHERE c.modeTitle = 'Double'
  AND NOT EXISTS (SELECT 1 FROM _se_old_tags t WHERE t.chartId = c.chartId AND t.labelTitle = 'DOUBLE')
UNION ALL
SELECT c.chartId, 'FREESTYLE', 'DELETE', 'SE'
FROM _se_active c JOIN _se_old_tags t USING (chartId)
WHERE c.modeTitle = 'Double' AND t.labelTitle = 'FREESTYLE'
UNION ALL
-- Collection has no active 3rd Double for 205, and no label event for it.
SELECT chartId, 'DOUBLE', 'DELETE', 'Collection'
FROM _se_chart_fix WHERE code = '205' AND modeTitle = 'Double'
UNION ALL
SELECT c.chartId, c.labelTitle, e.operationTitle, v.key
FROM _se_chart_ids c CROSS JOIN _se_new_events e JOIN _se_version v USING (versionId);

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY t.chartId, l.labelId), t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _se_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT c.chartLabelId, v.versionId, o.operationId, NULL
FROM _se_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel c ON c.chartId = t.chartId AND c.labelId = l.labelId
JOIN _se_version v ON v.key = t.versionKey JOIN operation o ON o.internalTitle = t.operationTitle
ON CONFLICT (chartLabelId, versionId) DO UPDATE
SET operationId = excluded.operationId, internalDescription = excluded.internalDescription;

WITH titles(code, languageTitle) AS (
    VALUES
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
JOIN _se_version p ON p.key = 'Collection' AND p.versionId = t.versionId
JOIN _se_version v ON v.key = 'SE';

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _se_version p ON p.key = 'Collection' AND p.versionId = b.versionId
JOIN _se_version v ON v.key = 'SE'
WHERE g.gameIdentifier IN ('304', '305');

-- Reuse existing fallback artwork without making new files for 304 and 305.
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, cv.operationId, cv.internalDescription
FROM songGameIdentifier g JOIN songCard c USING (songId) JOIN songCardVersion cv USING (songCardId)
JOIN _se_version p ON p.key = 'Collection' AND p.versionId = cv.versionId
JOIN _se_version v ON v.key = 'SE'
WHERE (g.gameIdentifier = '304' AND c.path = '/img/card/304-revive.png')
   OR (g.gameIdentifier = '305' AND c.path = '/img/card/305-revive.png');

DROP VIEW _se_tags;
DROP TABLE _se_old_tags;
DROP TABLE _se_active;
DROP VIEW _se_ratings;
DROP TABLE _se_chart_fix;
DROP TABLE _se_chart_ids;
DROP VIEW _se_new_events;
DROP TABLE _se_song_ids;
DROP TABLE _se_track;
DROP TABLE _se_chain;
DROP TABLE _se_version;

COMMIT;
