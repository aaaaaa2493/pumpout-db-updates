-- Iteration 12: complete the first arcade The Premiere catalog after 00–11.
-- Release table: https://yuuto.kr/w/펌프_잇_업_THE_PREMIERE/수록곡
-- International arcade menu: https://youtu.be/XWHIde6AAGA
-- Brazil arcade menus: https://youtu.be/E6whZlQbN-k, https://youtu.be/XIEEdO3EbLM,
-- https://youtu.be/DFFpnceh1Kw
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Early release guide and regional BPMs: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Apply once after 11: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _premiere_version AS
WITH releases(key, mixTitle) AS (
    VALUES
        ('Premiere', 'The Premiere'),
        ('PREX',     'The Prex')
)
SELECT r.key, v.versionId
FROM releases r JOIN mix m ON m.internalTitle = r.mixTitle
JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _premiere_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM _premiere_version p JOIN version v USING (versionId) WHERE p.key = 'Premiere'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

-- Take the international snapshot before adding the regional songs.
CREATE TEMP TABLE _premiere_active AS
WITH charts AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle, cv.internalDescription,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY p.depth) AS distance
    FROM chartVersion cv JOIN _premiere_chain p USING (versionId) JOIN operation o USING (operationId)
), songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY p.depth) AS distance
    FROM songVersion sv JOIN _premiere_chain p USING (versionId) JOIN operation o USING (operationId)
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY p.depth) AS distance
    FROM chartRatingVersion rv JOIN _premiere_chain p USING (versionId)
)
SELECT c.chartId, g.gameIdentifier AS code, e.internalDescription,
       r.chartRatingId, m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM charts e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN songs s ON s.songId = c.songId AND s.distance = 1 AND s.operationTitle <> 'DELETE'
LEFT JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
LEFT JOIN chartRating r USING (chartRatingId, chartId)
LEFT JOIN mode m USING (modeId) LEFT JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE';

CREATE TEMP TABLE _premiere_old_tags AS
WITH inherited AS (
    SELECT c.chartId, l.internalTitle AS labelTitle, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _premiere_active c JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _premiere_chain p USING (versionId)
    JOIN operation o USING (operationId)
)
SELECT chartId, labelTitle FROM inherited WHERE distance = 1 AND operationTitle <> 'DELETE';

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, a.chartId, v.versionId
FROM _premiere_active a JOIN _premiere_old_tags t USING (chartId) JOIN chartRating r USING (chartId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN difficulty d ON d.difficultyId = r.difficultyId AND d.internalTitle = '06'
JOIN _premiere_version v ON v.key = 'Premiere'
WHERE a.code = '212' AND t.labelTitle = 'HARD' AND a.chartRatingId IS NULL;

-- This Hard is selectable in Extra and PREX, but not in The Premiere.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT a.chartId, v.versionId, o.operationId, a.internalDescription
FROM _premiere_active a JOIN _premiere_old_tags t USING (chartId) CROSS JOIN _premiere_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Premiere' THEN 'DELETE' ELSE 'REVIVE' END
WHERE a.code = '312' AND t.labelTitle = 'HARD' AND a.difficultyTitle = '05';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT a.chartId, v.versionId, o.operationId, NULL
FROM _premiere_active a JOIN _premiere_version v ON v.key = 'Premiere'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE a.code = '516' AND a.internalDescription = 'Presumably this is Xtra Xpert. To check.';

WITH titles(code, languageTitle, title) AS (
    VALUES
        ('111', 'Korean',  '증오'),
        ('304', 'English', 'With My Lover'),
        ('304', 'Korean',  '님과 함께'),
        ('305', 'English', 'An Interesting View'),
        ('305', 'Korean',  '서울구경'),
        ('318', 'Korean',  '우리는'),
        ('413', 'Korean',  '뛰어봐'),
        ('414', 'Korean',  '런 투 유')
)
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM titles s JOIN songGameIdentifier g ON g.gameIdentifier = s.code
JOIN language l ON l.internalTitle = s.languageTitle
JOIN songTitle t ON t.songId = g.songId AND t.languageId = l.languageId AND t.title = s.title
JOIN _premiere_version v ON v.key = 'Premiere';

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM songGameIdentifier g JOIN songBpm b USING (songId) JOIN _premiere_version v ON v.key = 'Premiere'
WHERE (g.gameIdentifier = '304' AND b.bpmMin = 124 AND b.bpmMax = 124)
   OR (g.gameIdentifier = '305' AND b.bpmMin = 160 AND b.bpmMax = 160);

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId) JOIN _premiere_version v ON v.key = 'Premiere'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier IN ('304', '305') AND c.path = '/img/card/' || g.gameIdentifier || '-revive.png';

-- The Brazil build adds these eight songs. Their numeric codes are reused by
-- different songs in Rebirth, so close the regional code assignments at PREX.
CREATE TEMP TABLE _premiere_brazil_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, artistTitle TEXT NOT NULL, bpm REAL NOT NULL
);
INSERT INTO _premiere_brazil_track VALUES
    ('701', 'A Cerca',                'Skank',         158.4),
    ('702', 'De Volta Ao Planeta',    'Jota Quest',    108.1),
    ('703', 'Pensamento',             'Cidade Negra',   86.1),
    ('704', 'Popozuda Rock ''n Roll', 'De Falla',      130.2),
    ('705', 'Rebola Na Boa',           'Mr. Jam',       126),
    ('706', 'Sempre Assim',           'Jota Quest',    114),
    ('707', 'Uma Bomba',               'Braga Boys',     94.3),
    ('708', 'Vaqueiro Bom Demais',     'Limão Com Mel', 132);

CREATE TEMP TABLE _premiere_brazil_levels(
    code TEXT PRIMARY KEY, normal TEXT NOT NULL, hard TEXT NOT NULL, doubleLevel TEXT NOT NULL
);
INSERT INTO _premiere_brazil_levels VALUES
    ('701', '03', '07', '07'),
    ('702', '03', '05', '05'),
    ('703', '03', '05', '06'),
    ('704', '02', '06', '06'),
    ('705', '02', '03', '03'),
    ('706', '05', '06', '07'),
    ('707', '01', '04', '04'),
    ('708', '02', '05', '05');

CREATE TEMP TABLE _premiere_brazil_ids AS
SELECT t.*, c.cutId, cat.categoryId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _premiere_brazil_track t JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category cat ON cat.internalTitle = 'WORLD MUSIC';

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.artistTitle), t.artistTitle
FROM (SELECT DISTINCT artistTitle FROM _premiere_brazil_track) t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.artistTitle));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _premiere_brazil_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _premiere_brazil_ids t JOIN artist a ON lower(a.internalTitle) = lower(t.artistTitle);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier) + row_number() OVER (ORDER BY code), songId, code
FROM _premiere_brazil_ids;

CREATE TEMP VIEW _premiere_regional_events AS
SELECT v.versionId, o.operationId
FROM _premiere_version v JOIN operation o ON o.internalTitle = CASE v.key WHEN 'Premiere' THEN 'INSERT' ELSE 'DELETE' END;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, v.versionId, v.operationId, NULL
FROM _premiere_brazil_ids t JOIN songGameIdentifier g USING (songId) CROSS JOIN _premiere_regional_events v;

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory) + row_number() OVER (ORDER BY code), songId, categoryId
FROM _premiere_brazil_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, c.songId, v.versionId
FROM _premiere_brazil_ids t JOIN songCategory c USING (songId) JOIN _premiere_version v ON v.key = 'Premiere';

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm) + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _premiere_brazil_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, v.versionId
FROM _premiere_brazil_ids t JOIN songBpm b USING (songId) JOIN _premiere_version v ON v.key = 'Premiere';

-- No separate Korean localization is documented for these Portuguese titles.
INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + row_number() OVER (ORDER BY t.code, l.internalTitle),
       t.songId, l.languageId, t.title
FROM _premiere_brazil_ids t JOIN language l ON l.internalTitle IN ('English', 'Korean');

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT s.songTitleId, s.songId, s.languageId, v.versionId
FROM _premiere_brazil_ids t JOIN songTitle s USING (songId) JOIN _premiere_version v ON v.key = 'Premiere';

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code), songId,
       '/img/card/PREMIERE_BRAZIL_' || code || '.png', 0
FROM _premiere_brazil_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, v.versionId, v.operationId, NULL
FROM _premiere_brazil_ids t JOIN songCard c USING (songId) CROSS JOIN _premiere_regional_events v;

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT s.songId, v.versionId, v.operationId, NULL
FROM _premiere_brazil_ids s CROSS JOIN _premiere_regional_events v;

CREATE TEMP TABLE _premiere_brazil_charts AS
WITH slots(slot, labelTitle, modeTitle) AS (
    VALUES
        ('N', 'NORMAL', 'Single'),
        ('H', 'HARD',   'Single'),
        ('D', 'DOUBLE', 'Double')
)
SELECT t.songId, s.labelTitle, s.modeTitle,
       CASE s.slot WHEN 'N' THEN l.normal WHEN 'H' THEN l.hard ELSE l.doubleLevel END AS difficultyTitle,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY t.code, s.slot) AS chartId
FROM _premiere_brazil_ids t JOIN _premiere_brazil_levels l USING (code) CROSS JOIN slots s;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _premiere_brazil_charts;

-- ANDAMIRO is the fallback when the chart-specific author is unconfirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _premiere_brazil_charts c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, v.operationId, NULL
FROM _premiere_brazil_charts c CROSS JOIN _premiere_regional_events v;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId),
       c.chartId, m.modeId, d.difficultyId
FROM _premiere_brazil_charts c
JOIN mode m ON m.internalTitle = c.modeTitle JOIN difficulty d ON d.internalTitle = c.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, r.chartId, v.versionId
FROM _premiere_brazil_charts c JOIN chartRating r USING (chartId)
JOIN _premiere_version v ON v.key = 'Premiere';

CREATE TEMP VIEW _premiere_tag_fix AS
SELECT chartId, 'NORMAL' AS labelTitle, 'INSERT' AS operationTitle
FROM _premiere_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT chartId, labelTitle, 'DELETE'
FROM _premiere_old_tags WHERE labelTitle = 'EASY'
UNION ALL
SELECT chartId, 'DOUBLE', 'INSERT'
FROM _premiere_active WHERE modeTitle = 'Double'
UNION ALL
SELECT t.chartId, t.labelTitle, 'DELETE'
FROM _premiere_old_tags t JOIN _premiere_active a USING (chartId)
WHERE a.modeTitle = 'Double' AND t.labelTitle = 'FREESTYLE'
UNION ALL
SELECT chartId, 'CRAZY', 'INSERT'
FROM _premiere_active WHERE code = '516' AND internalDescription = 'Presumably this is Xtra Xpert. To check.';

CREATE TEMP VIEW _premiere_tags AS
SELECT f.chartId, f.labelTitle, v.versionId, o.operationId
FROM _premiere_tag_fix f JOIN _premiere_version v ON v.key = 'Premiere'
JOIN operation o ON o.internalTitle = f.operationTitle
UNION ALL
SELECT c.chartId, c.labelTitle, v.versionId, v.operationId
FROM _premiere_brazil_charts c CROSS JOIN _premiere_regional_events v
UNION ALL
SELECT c.chartId, 'LATIN AMERICA EXCLUSIVE', v.versionId, v.operationId
FROM _premiere_brazil_charts c CROSS JOIN _premiere_regional_events v;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, l.labelId),
       t.chartId, l.labelId
FROM (SELECT DISTINCT chartId, labelTitle FROM _premiere_tags) t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, t.operationId, NULL
FROM _premiere_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId;

DROP VIEW _premiere_tags;
DROP VIEW _premiere_tag_fix;
DROP TABLE _premiere_brazil_charts;
DROP VIEW _premiere_regional_events;
DROP TABLE _premiere_brazil_ids;
DROP TABLE _premiere_brazil_levels;
DROP TABLE _premiere_brazil_track;
DROP TABLE _premiere_old_tags;
DROP TABLE _premiere_active;
DROP TABLE _premiere_chain;
DROP TABLE _premiere_version;

COMMIT;
