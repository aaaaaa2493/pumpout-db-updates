-- Iteration 05: backfill the first arcade Exceed after 00–04.
-- Pump Haven ratings and mix appearances:
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Korean catalog titles: https://ko.wikipedia.org/wiki/펌프_잇_업_익시드
-- https://m.namu.moe/w/펌프%20잇%20업/수록곡
-- Monkey Magic in Exceed: https://youtu.be/VSQeCiaiAMo
-- Get the Party Started Nightmare: https://youtu.be/G6gOYzr_PD0
-- Love Is a Danger Zone Crazy: https://youtu.be/LipwHzDrXdA
-- Apply once after 04: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _exc_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _exc_release VALUES
    ('Perfect',    'The Perfect Collection', 'default'),
    ('Extra',      'Extra',                  'default'),
    ('Premiere',   'The Premiere',           'default'),
    ('PREX',       'The Prex',               'default'),
    ('Rebirth',    'The Rebirth',            'default'),
    ('Premiere 2', 'The Premiere 2',         'default'),
    ('PREX 2',     'The Prex 2',             'default'),
    ('Premiere 3', 'The Premiere 3',         'default'),
    ('PREX 3',     'The Prex 3',             'default'),
    ('Exceed',     'Exceed',                 'default'),
    ('Exceed 2',   'Exceed 2',               'default');

CREATE TEMP TABLE _exc_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'Exceed 2' AND v.internalTitle = 'default'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _exc_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _exc_version
SELECT r.key, v.versionId, p.position
FROM _exc_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _exc_chain p USING (versionId);

CREATE TEMP TABLE _exc_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, categoryTitle TEXT NOT NULL,
    bpm REAL NOT NULL, debut TEXT NOT NULL, artists TEXT NOT NULL
);
INSERT INTO _exc_track VALUES
    ('517', 'Space Fantasy',               'K-POP',       186,   'Perfect',    '["E-Paksa"]'),
    ('803', 'Burning Krypt',               'WORLD MUSIC',  96,   'Premiere 3', '["B-Legit","2Wice","4Tray"]'),
    ('804', 'Can You Feel Dis or Dat',      'WORLD MUSIC',  97,   'Premiere 3', '["2Wice"]'),
    ('808', 'DJ Nightmare',                'WORLD MUSIC', 114,   'Premiere 3', '["Rodney O","Joe Cooley"]'),
    ('817', 'Lovething',                   'WORLD MUSIC', 103,   'Premiere 3', '["Down Low"]'),
    ('819', 'You Don''t Wanna Runup',      'WORLD MUSIC', 107,   'Premiere 3', '["Rodney O","Joe Cooley"]'),
    ('823', 'Let''s Get the Party Started', 'WORLD MUSIC', 128.9, 'PREX 3',     '["P!nk"]'),
    ('916', 'Monkey Magic',                'K-POP',       151.9, 'Extra',      '["E-Paksa"]');

CREATE TEMP VIEW _exc_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder, CASE WHEN j.key = 0 THEN '' ELSE '&' END AS prefix
FROM _exc_track t, json_each(t.artists) j;

CREATE TEMP TABLE _exc_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (code, versionKey)
);
INSERT INTO _exc_history
SELECT code, debut, 'INSERT' FROM _exc_track;

INSERT INTO _exc_history VALUES
    ('517', 'Extra',      'DELETE'),
    ('517', 'Premiere',   'REVIVE'),
    ('517', 'Rebirth',    'DELETE'),
    ('517', 'Premiere 2', 'REVIVE'),
    ('517', 'PREX 2',     'DELETE'),
    ('517', 'PREX 3',     'REVIVE'),
    ('916', 'Premiere',   'DELETE'),
    ('916', 'PREX',       'REVIVE'),
    ('916', 'Rebirth',    'DELETE'),
    ('916', 'PREX 2',     'REVIVE');

INSERT INTO _exc_history
SELECT code, 'Exceed 2', 'DELETE' FROM _exc_track;

CREATE TEMP TABLE _exc_snapshot(
    code TEXT NOT NULL, versionKey TEXT NOT NULL,
    normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    oldDouble TEXT, halfDouble TEXT, prexNightmare TEXT,
    PRIMARY KEY (code, versionKey)
);
INSERT INTO _exc_snapshot (code, versionKey, normal, hard, crazy, oldDouble, halfDouble) VALUES
    ('517', 'Perfect',     5, 5,    7, 6, NULL),
    ('803', 'Premiere 3',  3, 5,    7, 5,    8),
    ('804', 'Premiere 3',  2, 3,    6, 4,    2),
    ('808', 'Premiere 3',  3, 4,    8, 4,    5),
    ('817', 'Premiere 3',  3, 5,    5, 7,    2),
    ('819', 'Premiere 3',  5, 6,    7, 6,    5),
    ('916', 'Extra',       3, 6, NULL, 7, NULL),
    ('916', 'Premiere 3',  3, 6,    6, 7, NULL);

-- PREX 3 used a skull display for Nightmare. BOSS documents the 823 chart continuing to Exceed.
-- The 817 skull-rated slot is not identified here with the later D12 pattern.
INSERT INTO _exc_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare, halfDouble, prexNightmare) VALUES
    ('517', 'PREX 3', 5, 5, 7, 6, NULL, NULL, NULL),
    ('803', 'PREX 3', 3, 5, 7, 5, NULL,    8, NULL),
    ('804', 'PREX 3', 2, 3, 6, 4, NULL,    2, NULL),
    ('808', 'PREX 3', 3, 4, 8, 4, NULL,    5, NULL),
    ('817', 'PREX 3', 3, 5, 5, 7, NULL,    2, '??'),
    ('819', 'PREX 3', 5, 6, 7, 6, NULL,    5, NULL),
    ('823', 'PREX 3', 2, 6, 7, 4, '??',    4, NULL),
    ('916', 'PREX 3', 3, 6, 5, 7, NULL, NULL, NULL);

INSERT INTO _exc_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare) VALUES
    ('517', 'Exceed', 4, 6, 11, 6, NULL),
    ('803', 'Exceed', 2, 4,  9, 6, NULL),
    ('804', 'Exceed', 2, 4, 11, 6, NULL),
    ('808', 'Exceed', 2, 4, 11, 5, NULL),
    ('817', 'Exceed', 2, 5, 10, 4,   12),
    ('819', 'Exceed', 3, 7, 13, 6, NULL),
    ('823', 'Exceed', 2, 6, 15, 6,   20),
    ('916', 'Exceed', 3, 6, 10, 6, NULL);

CREATE TEMP TABLE _exc_slot(key TEXT PRIMARY KEY, labelTitle TEXT, modeTitle TEXT NOT NULL);
INSERT INTO _exc_slot VALUES
    ('N',   'NORMAL',      'Single'),
    ('H',   'HARD',        'Single'),
    ('C',   'CRAZY',       'Single'),
    ('FS',  'FREESTYLE',   'Double'),
    ('NM',  'NIGHTMARE',   'Double'),
    ('NMP', 'NIGHTMARE',   'Double'),
    ('D',   NULL,          'Double'),
    ('HD',  'HALF-DOUBLE', 'Half-Double');

CREATE TEMP VIEW _exc_observed AS
SELECT x.code, x.versionKey, x.key AS slot,
       CASE WHEN x.level = '??' THEN '??' ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'N'   THEN normal
        WHEN 'H'   THEN hard
        WHEN 'C'   THEN crazy
        WHEN 'FS'  THEN freestyle
        WHEN 'NM'  THEN nightmare
        WHEN 'NMP' THEN prexNightmare
        WHEN 'D'   THEN oldDouble
        WHEN 'HD'  THEN halfDouble
    END AS level
    FROM _exc_snapshot CROSS JOIN _exc_slot
) x
WHERE x.level IS NOT NULL;

CREATE TEMP TABLE _exc_chart_event AS
WITH states AS (
    SELECT t.code, p.versionId, p.position,
           (SELECT h.operationTitle FROM _exc_history h JOIN _exc_version v ON v.key = h.versionKey
            WHERE h.code = t.code AND v.position <= p.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.versionKey FROM _exc_snapshot s JOIN _exc_version v ON v.key = s.versionKey
            WHERE s.code = t.code AND v.position <= p.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _exc_track t CROSS JOIN _exc_chain p
), ratings AS (
    SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
    FROM states s CROSS JOIN _exc_slot k
    LEFT JOIN _exc_observed o ON o.code = s.code AND o.versionKey = s.snapshot AND o.slot = k.key
                            AND s.operationTitle IN ('INSERT', 'REVIVE')
), transitions AS (
    SELECT *,
           lag(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position) AS previous,
           count(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position
                                        ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS seen
    FROM ratings
)
SELECT code, slot, versionId,
       CASE WHEN difficultyTitle IS NULL THEN 'DELETE'
            WHEN previous IS NULL THEN CASE WHEN seen = 0 THEN 'INSERT' ELSE 'REVIVE' END END AS operationTitle,
       difficultyTitle
FROM transitions
WHERE difficultyTitle IS NOT previous;

-- Restore the original Crazy on the existing 704 song; Crazy 18 in Exceed 2 is a different pattern.
WITH events(versionKey, operationTitle, difficultyTitle) AS (
    VALUES
        ('Rebirth',  'INSERT', '05'),
        ('Exceed',   NULL,     '11'),
        ('Exceed 2', 'DELETE', NULL)
)
INSERT INTO _exc_chart_event (code, slot, versionId, operationTitle, difficultyTitle)
SELECT '704', 'C', v.versionId, e.operationTitle, e.difficultyTitle
FROM events e JOIN _exc_version v ON v.key = e.versionKey;

CREATE TEMP VIEW _exc_chart_keys AS
SELECT e.code, e.slot, e.versionId, k.labelTitle, k.modeTitle
FROM _exc_chart_event e JOIN _exc_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP TABLE _exc_title(
    code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL, PRIMARY KEY (code, languageTitle)
);
INSERT INTO _exc_title SELECT code, 'English', title FROM _exc_track;
INSERT INTO _exc_title VALUES
    ('517', 'Korean', '스페이스 판타지'),
    ('803', 'Korean', '버닝 크립트'),
    ('804', 'Korean', '캔 유 필 디스 오어 댓'),
    ('808', 'Korean', 'DJ 나이트메어'),
    ('817', 'Korean', '러브씽'),
    ('819', 'Korean', '유 돈 워너 런 업'),
    ('823', 'Korean', '겟 더 파티 스타티드'),
    ('916', 'Korean', '몽키 매직');

CREATE TEMP TABLE _exc_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _exc_track t
LEFT JOIN cut c ON c.internalTitle = 'Arcade'
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _exc_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _exc_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _exc_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, c.creditOrder, c.prefix
FROM _exc_song_ids t JOIN _exc_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _exc_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _exc_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _exc_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _exc_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm)
       + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _exc_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _exc_song_ids t JOIN songBpm b USING (songId);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.code, st.languageTitle), t.songId, l.languageId, st.title
FROM _exc_song_ids t JOIN _exc_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT st.songTitleId, t.songId, st.languageId, t.debutVersionId
FROM _exc_song_ids t JOIN songTitle st USING (songId);

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard)
       + row_number() OVER (ORDER BY code), songId, '/img/card/' || code || '.png', 0
FROM _exc_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _exc_song_ids t JOIN songCard c USING (songId)
JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, NULL
FROM _exc_song_ids t JOIN _exc_history h USING (code)
LEFT JOIN _exc_version v ON v.key = h.versionKey
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _exc_chart_ids AS
SELECT k.code, k.slot, k.modeTitle, k.labelTitle, k.versionId, g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code, k.slot) AS chartId
FROM _exc_chart_keys k LEFT JOIN songGameIdentifier g ON g.gameIdentifier = k.code;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _exc_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        -- Explicit ANDAMIRO credits: https://youtu.be/tSLaeUb2bbE and https://youtu.be/G6gOYzr_PD0
        ('823', 'ANDAMIRO', '["C","NM"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('517', 'ANDAMIRO', '["N","H","C","FS","D"]'),
        ('704', 'ANDAMIRO', '["C"]'),
        ('803', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('804', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('808', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('817', 'ANDAMIRO', '["N","H","C","FS","NM","NMP","D","HD"]'),
        ('819', 'ANDAMIRO', '["N","H","C","FS","D","HD"]'),
        ('823', 'ANDAMIRO', '["N","H","FS","HD"]'),
        ('916', 'ANDAMIRO', '["N","H","C","FS","D"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x CROSS JOIN json_each(x.slots) j
LEFT JOIN _exc_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId, NULL
FROM _exc_chart_ids c JOIN _exc_chart_event e USING (code, slot)
JOIN operation o ON o.internalTitle = e.operationTitle
WHERE e.operationTitle IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.difficultyTitle), x.chartId, m.modeId, d.difficultyId
FROM (
    SELECT DISTINCT c.chartId, c.modeTitle, e.difficultyTitle
    FROM _exc_chart_ids c JOIN _exc_chart_event e USING (code, slot)
    WHERE e.difficultyTitle IS NOT NULL
) x
LEFT JOIN mode m ON m.internalTitle = x.modeTitle
LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, e.versionId
FROM _exc_chart_ids c JOIN _exc_chart_event e USING (code, slot)
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY c.chartId), c.chartId, l.labelId
FROM _exc_chart_ids c JOIN label l ON l.internalTitle = c.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, c.versionId, o.operationId, NULL
FROM _exc_chart_ids c JOIN label l ON l.internalTitle = c.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
JOIN operation o ON o.internalTitle = 'INSERT';

-- Reuse the Korean title rows added in 04; only Run to You needs a new title.
INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) + 1 FROM songTitle), g.songId, l.languageId, '런 투 유'
FROM songGameIdentifier g JOIN language l ON l.internalTitle = 'Korean'
WHERE g.gameIdentifier = '414';

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, x.versionId
FROM songGameIdentifier g JOIN songTitle t USING (songId)
JOIN language l ON l.languageId = t.languageId AND l.internalTitle = 'Korean'
JOIN _exc_version x ON x.key = 'Exceed'
WHERE g.gameIdentifier = '414';

-- Reuse Exceed 2's metadata in Exceed, without changing the later events.
INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, x.versionId
FROM songTitleVersion t JOIN songGameIdentifier g USING (songId) JOIN language l USING (languageId)
JOIN _exc_version src ON src.key = 'Exceed 2' AND src.versionId = t.versionId
JOIN _exc_version x ON x.key = 'Exceed'
WHERE g.gameIdentifier = '913'
   OR (g.gameIdentifier IN ('318', '413', '821', '906', 'A08', 'A11', 'A12')
       AND l.internalTitle = 'Korean');

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, b.songId, x.versionId
FROM songBpmVersion b JOIN songGameIdentifier g USING (songId)
JOIN _exc_version src ON src.key = 'Exceed 2' AND src.versionId = b.versionId
JOIN _exc_version x ON x.key = 'Exceed'
WHERE g.gameIdentifier = '913';

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, x.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN songCard c USING (songId)
JOIN _exc_version x ON x.key = 'Exceed'
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE g.gameIdentifier = '913' AND c.path = '/img/card/913.png';

DROP TABLE _exc_chart_ids;
DROP TABLE _exc_song_ids;
DROP TABLE _exc_title;
DROP VIEW _exc_chart_keys;
DROP TABLE _exc_chart_event;
DROP VIEW _exc_observed;
DROP TABLE _exc_slot;
DROP TABLE _exc_snapshot;
DROP TABLE _exc_history;
DROP VIEW _exc_credits;
DROP TABLE _exc_track;
DROP TABLE _exc_version;
DROP TABLE _exc_chain;
DROP TABLE _exc_release;

COMMIT;
