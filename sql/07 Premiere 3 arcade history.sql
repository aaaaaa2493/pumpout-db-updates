-- Iteration 07: complete the arcade Premiere 3 catalog after 00–06.
-- Pump Haven ratings: https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- Mix appearances: https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Release-specific tables: https://gamefaqs.gamespot.com/arcade/583501-pump-it-up-the-rebirth/faqs/23388
-- Korean titles and early ratings: https://yuuto.kr/w/펌프_잇_업_THE_PREMIERE_3/수록곡
-- Premiere 3 menu ratings: https://youtu.be/PPd3VUIVIOA, https://youtu.be/ptL2j2R9PSM, https://youtu.be/ugoyyPfD8Rw
-- The Waves Full Double: https://youtu.be/ZvTxupRFG9I?t=2
-- Apply once after 06: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _prem3_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL);
INSERT INTO _prem3_release VALUES
    ('OBG',        '3rd O.B.G'),
    ('Rebirth',    'The Rebirth'),
    ('PREX 2',     'The Prex 2'),
    ('Premiere 3', 'The Premiere 3'),
    ('PREX 3',     'The Prex 3');

CREATE TEMP TABLE _prem3_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'The Prex 3' AND v.internalTitle = 'default'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, depth FROM ancestors;

CREATE TEMP TABLE _prem3_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL);
INSERT INTO _prem3_version
SELECT r.key, v.versionId
FROM _prem3_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = 'default';

CREATE TEMP TABLE _prem3_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, koreanTitle TEXT NOT NULL,
    artistTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL
);
INSERT INTO _prem3_track VALUES
    ('320', 'Tell Me',    '말해줘',   'Jinusean', 120,   'OBG'),
    ('720', 'I Love You', '사랑해',   'Jewelry',  161.1, 'Rebirth'),
    ('733', 'The Waves',  '파도',     'UN',       138.1, 'Rebirth'),
    ('734', 'Always',     '올웨이즈', 'Boy Club', 123,   'Rebirth');

CREATE TEMP TABLE _prem3_levels(
    code TEXT PRIMARY KEY, normal TEXT, hard TEXT, crazy TEXT, halfDouble TEXT, fullDouble TEXT
);
INSERT INTO _prem3_levels VALUES
    ('320', NULL, '04', NULL, NULL, NULL),
    ('720', '01', '04', '02', '03', '03'),
    ('733', '04', '05', '04', '04', '04'),
    ('734', '04', '04', '05', '04', '04');

CREATE TEMP TABLE _prem3_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL);
INSERT INTO _prem3_slot VALUES
    ('N',  'NORMAL',      'Single'),
    ('H',  'HARD',        'Single'),
    ('C',  'CRAZY',       'Single'),
    ('HD', 'HALF-DOUBLE', 'Half-Double'),
    ('FD', 'FULL DOUBLE', 'Double');

-- The hardware mode is still Double. Full Double is its Premiere 3 menu label.
INSERT INTO label (labelId, internalTitle, sortOrder, description)
SELECT max(labelId) + 1, 'FULL DOUBLE', max(sortOrder) + 1, 'Full Double in the Premiere 3 arcade menu.'
FROM label;

CREATE TEMP TABLE _prem3_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _prem3_track t
JOIN cut c ON c.internalTitle = 'Arcade'
JOIN category cat ON cat.internalTitle = 'K-POP'
JOIN _prem3_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY t.artistTitle), t.artistTitle
FROM _prem3_track t
WHERE NOT EXISTS (SELECT 1 FROM artist a WHERE lower(a.internalTitle) = lower(t.artistTitle));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _prem3_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, 0, ''
FROM _prem3_song_ids t JOIN artist a ON lower(a.internalTitle) = lower(t.artistTitle);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _prem3_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _prem3_song_ids t JOIN songGameIdentifier g USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _prem3_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _prem3_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm)
       + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _prem3_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _prem3_song_ids t JOIN songBpm b USING (songId);

CREATE TEMP VIEW _prem3_titles AS
SELECT songId, 'English' AS languageTitle, title FROM _prem3_song_ids
UNION ALL
SELECT songId, 'Korean', koreanTitle FROM _prem3_song_ids;

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.songId, t.languageTitle), t.songId, l.languageId, t.title
FROM _prem3_titles t JOIN language l ON l.internalTitle = t.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, s.songId, t.languageId, s.debutVersionId
FROM _prem3_song_ids s JOIN songTitle t USING (songId);

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard)
       + row_number() OVER (ORDER BY code), songId, '/img/card/' || code || '.png', 0
FROM _prem3_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _prem3_song_ids t JOIN songCard c USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, t.debutVersionId, o.operationId, NULL
FROM _prem3_song_ids t JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _prem3_song_ids t JOIN _prem3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'DELETE';

CREATE TEMP TABLE _prem3_chart_ids AS
WITH observed AS (
    SELECT t.songId, l.code, k.key AS slot, k.modeTitle, k.labelTitle, t.debutVersionId,
           CASE k.key WHEN 'N' THEN l.normal WHEN 'H' THEN l.hard WHEN 'C' THEN l.crazy
                      WHEN 'HD' THEN l.halfDouble WHEN 'FD' THEN l.fullDouble END AS difficultyTitle
    FROM _prem3_levels l JOIN _prem3_song_ids t USING (code) CROSS JOIN _prem3_slot k
)
SELECT *, (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY code, slot) AS chartId
FROM observed WHERE difficultyTitle IS NOT NULL;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _prem3_chart_ids;

-- Use ANDAMIRO as the fallback where no chart-specific author is confirmed.
INSERT INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM _prem3_chart_ids c JOIN stepmaker s ON s.internalTitle = 'ANDAMIRO';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, c.debutVersionId, o.operationId, NULL
FROM _prem3_chart_ids c JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prem3_chart_ids c JOIN _prem3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'DELETE'
UNION ALL
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prem3_chart_ids c JOIN _prem3_version v ON v.key IN ('PREX 2', 'Premiere 3')
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'PREX 2' THEN 'DELETE' ELSE 'REVIVE' END
WHERE c.slot = 'HD';

-- The Waves' earlier Double is D3 in the adjacent-version table. D4 is
-- specifically documented for Premiere 3.
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY c.chartId),
       c.chartId, m.modeId, d.difficultyId
FROM _prem3_chart_ids c JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = CASE WHEN c.code = '733' AND c.slot = 'FD' THEN '03'
                                          ELSE c.difficultyTitle END;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, c.debutVersionId
FROM _prem3_chart_ids c JOIN chartRating r USING (chartId);

-- Resolve the inherited chart state before applying Premiere 3-only fixes.
CREATE TEMP TABLE _prem3_active_chart AS
WITH events AS (
    SELECT cv.chartId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cv.chartId ORDER BY a.depth) AS distance
    FROM chartVersion cv JOIN _prem3_chain a USING (versionId) JOIN operation o USING (operationId)
    WHERE a.depth > 0
), songs AS (
    SELECT sv.songId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY sv.songId ORDER BY a.depth) AS distance
    FROM songVersion sv JOIN _prem3_chain a USING (versionId) JOIN operation o USING (operationId)
    WHERE a.depth > 0
), ratings AS (
    SELECT rv.chartId, rv.chartRatingId,
           row_number() OVER (PARTITION BY rv.chartId ORDER BY a.depth) AS distance
    FROM chartRatingVersion rv JOIN _prem3_chain a USING (versionId)
    WHERE a.depth > 0
)
SELECT c.chartId, g.gameIdentifier AS code, r.chartRatingId, r.modeId,
       m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
FROM events e JOIN chart c USING (chartId)
JOIN songs s ON s.songId = c.songId AND s.distance = 1 AND s.operationTitle <> 'DELETE'
JOIN songGameIdentifier g USING (songId)
JOIN ratings q ON q.chartId = c.chartId AND q.distance = 1
JOIN chartRating r USING (chartRatingId, chartId)
JOIN mode m USING (modeId) JOIN difficulty d USING (difficultyId)
WHERE e.distance = 1 AND e.operationTitle <> 'DELETE';

CREATE TEMP TABLE _prem3_rating_fix AS
WITH fixes(code, modeTitle, previousLevel, newLevel) AS (
    VALUES
        ('733', 'Double', '03', '04'),
        ('813', 'Single', '01', '07'),
        ('815', 'Single', '05', '06'),
        ('916', 'Single', '06', '05'),
        ('916', 'Double', '07', '06')
)
SELECT c.chartId, c.chartRatingId AS previousRatingId, c.modeId, f.newLevel, f.code
FROM fixes f JOIN _prem3_active_chart c ON c.code = f.code AND c.modeTitle = f.modeTitle
                                     AND c.difficultyTitle = f.previousLevel
WHERE f.code NOT IN ('813', '815', '916') OR f.modeTitle = 'Double' OR EXISTS (
    SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
    WHERE cl.chartId = c.chartId AND l.internalTitle = CASE f.code WHEN '813' THEN 'HARD' ELSE 'CRAZY' END
);

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating) + row_number() OVER (ORDER BY f.chartId),
       f.chartId, f.modeId, d.difficultyId
FROM _prem3_rating_fix f JOIN difficulty d ON d.internalTitle = f.newLevel
WHERE NOT EXISTS (
    SELECT 1 FROM chartRating r WHERE r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
);

-- Some existing charts already have a Premiere 3 rating row. Replace that
-- binding only, then keep the previous inherited value in PREX 3 if needed.
DELETE FROM chartRatingVersion
WHERE versionId = (SELECT versionId FROM _prem3_version WHERE key = 'Premiere 3')
  AND chartId IN (SELECT chartId FROM _prem3_rating_fix);

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, v.versionId
FROM _prem3_rating_fix f JOIN difficulty d ON d.internalTitle = f.newLevel
JOIN chartRating r ON r.chartId = f.chartId AND r.modeId = f.modeId AND r.difficultyId = d.difficultyId
JOIN _prem3_version v ON v.key = 'Premiere 3'
UNION ALL
SELECT f.previousRatingId, f.chartId, v.versionId
FROM _prem3_rating_fix f JOIN _prem3_version v ON v.key = 'PREX 3'
WHERE f.code <> '733' AND NOT EXISTS (
    SELECT 1 FROM chartRatingVersion rv WHERE rv.chartId = f.chartId AND rv.versionId = v.versionId
);

-- Keep the original Vook Half-Double; 06 already excludes this copy in PREX 3.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, v.versionId, o.operationId, NULL
FROM _prem3_active_chart c JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'PREMIERE 2'
JOIN _prem3_version v ON v.key = 'Premiere 3'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE c.code = '735' AND c.modeTitle = 'Half-Double';

CREATE TEMP VIEW _prem3_tags AS
SELECT c.chartId, c.labelTitle,
       CASE WHEN c.slot = 'FD' THEN v.versionId ELSE c.debutVersionId END AS versionId
FROM _prem3_chart_ids c JOIN _prem3_version v ON v.key = 'Premiere 3'
UNION
SELECT c.chartId, 'FULL DOUBLE', v.versionId
FROM _prem3_active_chart c JOIN _prem3_version v ON v.key = 'Premiere 3'
WHERE c.modeTitle = 'Double'
UNION
SELECT c.chartId, 'CRAZY', v.versionId
FROM _prem3_active_chart c JOIN _prem3_version v ON v.key = 'Premiere 3'
WHERE c.code = '516' AND c.modeTitle = 'Single' AND c.difficultyTitle = '09';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel) + row_number() OVER (ORDER BY t.chartId, t.labelTitle),
       t.chartId, l.labelId
FROM _prem3_tags t JOIN label l ON l.internalTitle = t.labelTitle
WHERE NOT EXISTS (SELECT 1 FROM chartLabel cl WHERE cl.chartId = t.chartId AND cl.labelId = l.labelId);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _prem3_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN operation o ON o.internalTitle = 'INSERT'
UNION ALL
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _prem3_tags t JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.chartId = t.chartId AND cl.labelId = l.labelId
JOIN _prem3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE t.labelTitle = 'FULL DOUBLE';

-- Preserve the inherited Freestyle label in PREX 3 for the five charts
-- where it was previously set before or in Premiere 3.
CREATE TEMP TABLE _prem3_freestyle AS
WITH inherited AS (
    SELECT cl.chartLabelId, o.internalTitle AS operationTitle,
           row_number() OVER (PARTITION BY cl.chartLabelId ORDER BY p.depth) AS distance
    FROM _prem3_tags t JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    JOIN chartLabelVersion lv USING (chartLabelId) JOIN _prem3_chain p USING (versionId)
    JOIN operation o USING (operationId)
    WHERE t.labelTitle = 'FULL DOUBLE' AND l.internalTitle = 'FREESTYLE' AND p.depth > 0
)
SELECT chartLabelId FROM inherited WHERE distance = 1 AND operationTitle <> 'DELETE';

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT f.chartLabelId, v.versionId, o.operationId, NULL
FROM _prem3_freestyle f JOIN _prem3_version v ON v.key = 'PREX 3'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabelVersion lv WHERE lv.chartLabelId = f.chartLabelId AND lv.versionId = v.versionId
);

UPDATE chartLabelVersion
SET operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
WHERE versionId = (SELECT versionId FROM _prem3_version WHERE key = 'Premiere 3')
  AND chartLabelId IN (SELECT chartLabelId FROM _prem3_freestyle);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT f.chartLabelId, v.versionId, o.operationId, NULL
FROM _prem3_freestyle f JOIN _prem3_version v ON v.key = 'Premiere 3'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabelVersion lv WHERE lv.chartLabelId = f.chartLabelId AND lv.versionId = v.versionId
);

-- Reuse the Korean title rows already present in PREX 3.
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, dst.versionId
FROM songTitleVersion t JOIN songGameIdentifier g USING (songId) JOIN language l USING (languageId)
JOIN _prem3_version src ON src.key = 'PREX 3' AND src.versionId = t.versionId
JOIN _prem3_version dst ON dst.key = 'Premiere 3'
WHERE g.gameIdentifier IN ('318', '413') AND l.internalTitle = 'Korean';

DROP TABLE _prem3_freestyle;
DROP VIEW _prem3_tags;
DROP TABLE _prem3_rating_fix;
DROP TABLE _prem3_active_chart;
DROP TABLE _prem3_chart_ids;
DROP VIEW _prem3_titles;
DROP TABLE _prem3_song_ids;
DROP TABLE _prem3_slot;
DROP TABLE _prem3_levels;
DROP TABLE _prem3_track;
DROP TABLE _prem3_version;
DROP TABLE _prem3_chain;
DROP TABLE _prem3_release;

COMMIT;
