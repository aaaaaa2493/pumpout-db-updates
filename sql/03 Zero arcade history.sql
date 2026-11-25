-- Iteration 03: backfill Zero Arcade, Remix Station and Another after 00–02.
-- Pump Haven song lists and mix appearances:
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200122221553/http://www.ph-online.net/html/ph_songlist3.html
-- https://web.archive.org/web/20200220213317/http://www.ph-online.net/html/ph_songlist4.html
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- Zero menu: https://youtu.be/tz_7ut6hzv8
-- Zero releases, Korean titles and unlocks: https://m.namu.moe/w/펌프%20잇%20업%20ZERO
-- https://github.com/pumpitupdev/piu-game-docs/blob/main/game/17-zero.md
-- Zero point unlocks: https://gamefaqs.gamespot.com/arcade/931745-pump-it-up-zero/faqs/42653
-- Chart credits: https://m.blog.naver.com/pumpddr1/220106010463
-- Exceed 2 chart changes: https://cjiwakura.proboards.com/thread/11/pump-exceed-tracklist-game-information
-- B52 early Double: https://youtu.be/sLpLxJT32n8
-- PREX 3 Nightmare uses a skull display: https://m.namu.moe/w/펌프%20잇%20업%20THE%20PREX%203#s-2.5
-- The Rap: Act 3 in Zero: https://youtu.be/LRNNog4tOs8 and https://youtu.be/mA85tGAmw4U
-- Zero Another (Eres Para Mi / Final Audition 2): https://youtu.be/oCG_dqxPX9I and https://youtu.be/FhuizMfoXdA
-- Another mission rewards: https://youtu.be/bsrLnFV_jdA and https://youtu.be/l9CJyMY4UOQ
-- Apply once after 02: sqlite3 -bail DATABASE < FILE

BEGIN IMMEDIATE;

CREATE TEMP TABLE _zero_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _zero_release VALUES
    ('1st',        'The 1st Dance Floor',        'default'),
    ('2nd',        '2nd Ultimate Remix',         'default'),
    ('3rd',        '3rd O.B.G',                  'default'),
    ('Collection', 'The Collection',             'default'),
    ('Extra',      'Extra',                      'default'),
    ('Premiere',   'The Premiere',               'default'),
    ('PREX',       'The Prex',                   'default'),
    ('Rebirth',    'The Rebirth',                'default'),
    ('Premiere 2', 'The Premiere 2',             'default'),
    ('PREX 2',     'The Prex 2',                 'default'),
    ('Premiere 3', 'The Premiere 3',             'default'),
    ('PREX 3',     'The Prex 3',                 'default'),
    ('Exceed',     'Exceed',                     'default'),
    ('Exceed 2',   'Exceed 2',                   'default'),
    ('Zero',       'Zero',                       'default'),
    ('NX',         'NX / New Xenesis',           '1.05');

CREATE TEMP TABLE _zero_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'NX / New Xenesis' AND v.internalTitle = '1.05'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _zero_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _zero_version
SELECT r.key, v.versionId, c.position
FROM _zero_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _zero_chain c USING (versionId);

CREATE TEMP TABLE _zero_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, cutTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL,
    artists TEXT NOT NULL
);
INSERT INTO _zero_track VALUES
    ('108', 'Come To Me',          'Arcade', 'K-POP',    137,   '1st',      '["CLON"]'),
    ('202', 'Hate',                'Arcade', 'ORIGINAL',  90.4, '2nd',      '["BanYa"]'),
    ('730', 'Perfect!',            'Arcade', 'K-POP',    132,   'Rebirth',  '["Diva"]'),
    ('910', 'The Rap: Act 3',      'Arcade', 'K-POP',     98,   'Extra',    '["Honey Family"]'),
    ('B04', 'Go Away!',            'Arcade', 'K-POP',    132,   'Exceed 2', '["B.M.K."]'),
    ('B07', 'U',                   'Arcade', 'K-POP',    111,   'Exceed 2', '["Ju Dain"]'),
    ('B10', 'Eternity',            'Arcade', 'K-POP',    120,   'Exceed 2', '["Uhm Jung Hwa"]'),
    ('B27', 'Lexy & 1TYM Remix',   'Remix',  'K-POP',    123,   'Exceed 2', '["LEXY","1TYM"]'),
    ('B50', 'World Remix',         'Remix',  'WORLD MUSIC', 128, 'Exceed 2', '["Down Low","Mozquito","B.M.K.","Uhm Jung Hwa"]'),
    ('B52', 'Novasonic Remix',     'Remix',  'K-POP',    136,   '3rd',      '["Novasonic"]'),
    ('C13', 'All Famy',            'Arcade', 'K-POP',     94,   'Zero',     '["Eun Ji Won"]');
-- B27 uses Pump Haven's 123 BPM; Namu gives 120 for the early releases.
-- B50's mixed Pop / K-Pop credit is catalogued under WORLD MUSIC.

CREATE TEMP TABLE _zero_code_event(
    code TEXT NOT NULL, gameIdentifier TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    PRIMARY KEY (code, gameIdentifier, versionKey)
);
INSERT INTO _zero_code_event VALUES
    ('B52', '326', '3rd',      'INSERT'),
    ('B52', '326', 'Extra',    'DELETE'),
    ('B52', 'B52', 'Exceed 2', 'INSERT');

-- 108.png belongs to Everybody Got 2 Know; 202.png belongs to HER.
CREATE TEMP VIEW _zero_card_path AS
SELECT code, '/img/card/' ||
       CASE code WHEN '108' THEN 'Zero_Come_To_Me' WHEN '202' THEN 'Zero_Hate' ELSE code END || '.png' AS path
FROM _zero_track;

CREATE TEMP TABLE _zero_guard(
    missingPrerequisite INTEGER NOT NULL, duplicateCode INTEGER NOT NULL,
    ambiguous809 INTEGER NOT NULL, duplicateCardPath INTEGER NOT NULL
);
CREATE TEMP TRIGGER _zero_stop BEFORE INSERT ON _zero_guard
BEGIN
    SELECT RAISE(ROLLBACK, 'Zero backfill: apply iteration 02 first') WHERE NEW.missingPrerequisite;
    SELECT RAISE(ROLLBACK, 'Zero backfill: song codes already exist; use the previous database') WHERE NEW.duplicateCode;
    SELECT RAISE(ROLLBACK, 'Zero backfill: expected exactly one song identifier for code 809') WHERE NEW.ambiguous809;
    SELECT RAISE(ROLLBACK, 'Zero backfill: a song card path is already in use') WHERE NEW.duplicateCardPath;
END;
INSERT INTO _zero_guard
SELECT NOT EXISTS (SELECT 1 FROM songGameIdentifier WHERE gameIdentifier = 'D37')
       OR NOT EXISTS (SELECT 1 FROM songGameIdentifier WHERE gameIdentifier = '809'),
       EXISTS (
           SELECT 1 FROM songGameIdentifier g
           WHERE upper(g.gameIdentifier) IN (
               SELECT code FROM _zero_track
               UNION SELECT gameIdentifier FROM _zero_code_event
           )
       ),
       (SELECT count(*) FROM songGameIdentifier WHERE gameIdentifier = '809') <> 1,
       EXISTS (
           SELECT 1 FROM _zero_card_path p JOIN songCard c ON c.path = p.path COLLATE NOCASE
       );
DROP TABLE _zero_guard;

CREATE TEMP VIEW _zero_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder,
       CASE WHEN j.key = 0 THEN '' ELSE '&' END AS prefix
FROM _zero_track t, json_each(t.artists) j;

CREATE TEMP TABLE _zero_history(
    code TEXT NOT NULL, versionKey TEXT NOT NULL, operationTitle TEXT NOT NULL,
    description TEXT, PRIMARY KEY (code, versionKey)
);
INSERT INTO _zero_history
SELECT code, debut, 'INSERT', NULL FROM _zero_track;

INSERT INTO _zero_history VALUES
    ('108', '2nd',        'DELETE', NULL),
    ('108', 'Collection', 'REVIVE', NULL),
    ('108', 'Extra',      'DELETE', NULL),
    ('108', 'Premiere',   'REVIVE', NULL),
    ('108', 'Rebirth',    'DELETE', NULL),
    ('108', 'Premiere 2', 'REVIVE', NULL),
    ('108', 'PREX 2',     'DELETE', NULL),
    ('108', 'Premiere 3', 'REVIVE', NULL),
    ('202', '3rd',        'DELETE', NULL),
    ('202', 'Collection', 'REVIVE', NULL),
    ('202', 'Extra',      'DELETE', NULL),
    ('202', 'Premiere',   'REVIVE', NULL),
    ('202', 'Rebirth',    'DELETE', NULL),
    ('202', 'Premiere 2', 'REVIVE', NULL),
    ('202', 'PREX 2',     'DELETE', NULL),
    ('202', 'PREX 3',     'REVIVE', NULL),
    ('910', 'Premiere',   'DELETE', NULL),
    ('910', 'PREX',       'REVIVE', NULL),
    ('910', 'Rebirth',    'DELETE', NULL),
    ('910', 'PREX 2',     'REVIVE', NULL),
    ('910', 'Premiere 3', 'DELETE', NULL),
    ('910', 'Exceed 2',   'REVIVE', NULL),
    ('B52', 'Extra',      'DELETE', NULL),
    ('B52', 'Exceed 2',   'REVIVE', NULL);

INSERT INTO _zero_history
SELECT code, 'NX', 'DELETE',
       CASE WHEN code IN ('108', 'B07') THEN 'NX: World Tour only.' END
FROM _zero_track;

CREATE TEMP TABLE _zero_snapshot(
    code TEXT NOT NULL, versionKey TEXT NOT NULL,
    normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    oldDouble TEXT, halfDouble TEXT, remix TEXT, remixDouble TEXT,
    PRIMARY KEY (code, versionKey)
);

-- Early mode ratings are kept separate from the five Exceed-era slots.
INSERT INTO _zero_snapshot (code, versionKey, normal, hard, crazy, oldDouble, halfDouble, remix, remixDouble) VALUES
    ('108', '1st',        3,    6, NULL,    6, NULL, NULL, NULL),
    ('202', '2nd',        1,    4, NULL,    4, NULL, NULL, NULL),
    ('730', 'Rebirth',    3,    5,    6,    4,    5, NULL, NULL),
    -- Half-Double is absent in PREX 2 and returns in Premiere 3.
    ('730', 'PREX 2',     3,    5,    6,    4, NULL, NULL, NULL),
    ('730', 'Premiere 3', 3,    5,    6,    4,    5, NULL, NULL),
    ('910', 'Extra',      2,    5, NULL,    3, NULL, NULL, NULL),
    ('B52', '3rd',     NULL, NULL, NULL, NULL, NULL,    6,    6);

-- The PREX 3 Nightmare of Perfect! is not identified with the Exceed D13.
INSERT INTO _zero_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare, halfDouble) VALUES
    ('108', 'PREX 3',     3,    6,    4,    6, NULL, NULL),
    ('202', 'PREX 3',     1,    4, NULL,    4, NULL, NULL),
    ('730', 'PREX 3',     3,    5,    6,    4, '??',    5);

INSERT INTO _zero_snapshot (code, versionKey, normal, hard, crazy, freestyle, nightmare) VALUES
    ('108', 'Exceed',     2,    5,    8,    4, NULL),
    ('202', 'Exceed',     1,    4, NULL,    3, NULL),
    ('730', 'Exceed',     1,    5,   10,    3,   13),
    ('108', 'Exceed 2',   2,    5,    9,    5,   12),
    ('730', 'Exceed 2',   1,    5,   10,    4,   13),
    ('910', 'Exceed 2',   3,    5,   12,    5,   13),
    ('B04', 'Exceed 2',   2,    6,   11,    5,   15),
    ('B07', 'Exceed 2',   3,    6,   11,    6,   14),
    ('B10', 'Exceed 2',   1,    5,    9,    5,   12),
    ('B27', 'Exceed 2', NULL,   7,   11,    8, NULL),
    ('B50', 'Exceed 2', NULL,   5,    9,    6, NULL),
    ('B52', 'Exceed 2', NULL,   7,   11,    9, NULL),
    ('202', 'Zero',       1,    3, NULL,    4, NULL),
    ('C13', 'Zero',       2,    3, NULL,    4, NULL);

CREATE TEMP TABLE _zero_slot(key TEXT PRIMARY KEY, labelTitle TEXT, modeTitle TEXT NOT NULL, another INTEGER NOT NULL);
INSERT INTO _zero_slot VALUES
    ('N',  'NORMAL',      'Single',      0),
    ('H',  'HARD',        'Single',      0),
    ('C',  'CRAZY',       'Single',      0),
    ('C2', 'CRAZY',       'Single',      0),
    ('C3', 'CRAZY',       'Single',      0),
    ('FS', 'FREESTYLE',   'Double',      0),
    ('NM', 'NIGHTMARE',   'Double',      0),
    ('NMP','NIGHTMARE',   'Double',      0),
    ('AF', 'FREESTYLE',   'Double',      1),
    ('D',  NULL,          'Double',      0),
    ('HD', 'HALF-DOUBLE', 'Half-Double', 0),
    ('R',  NULL,          'Single',      0),
    ('RD', NULL,          'Double',      0);

CREATE TEMP VIEW _zero_observed AS
SELECT x.code, x.versionKey,
       CASE WHEN x.code = '108' AND x.key = 'C' AND x.versionKey = 'Exceed 2' THEN 'C2'
            WHEN x.code = '108' AND x.key = 'C' AND x.versionKey = 'PREX 3' THEN 'C3'
            WHEN x.code = '730' AND x.key = 'NM' AND x.versionKey = 'PREX 3' THEN 'NMP'
            ELSE x.key END AS slot,
       CASE WHEN x.level = '??' THEN '??' ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'N' THEN normal WHEN 'H' THEN hard WHEN 'C' THEN crazy
        WHEN 'FS' THEN freestyle WHEN 'NM' THEN nightmare
        WHEN 'D' THEN oldDouble WHEN 'HD' THEN halfDouble
        WHEN 'R' THEN remix WHEN 'RD' THEN remixDouble
    END AS level
    FROM _zero_snapshot CROSS JOIN _zero_slot
) x
WHERE x.level IS NOT NULL;

CREATE TEMP TABLE _zero_chart_event AS
WITH states AS (
    SELECT t.code, c.versionId, c.position,
           (SELECT h.operationTitle FROM _zero_history h JOIN _zero_version v ON v.key = h.versionKey
            WHERE h.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.versionKey FROM _zero_snapshot s JOIN _zero_version v ON v.key = s.versionKey
            WHERE s.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _zero_track t CROSS JOIN _zero_chain c
), ratings AS (
    SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
    FROM states s CROSS JOIN _zero_slot k
    LEFT JOIN _zero_observed o ON o.code = s.code AND o.versionKey = s.snapshot AND o.slot = k.key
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

-- C1809 is an Another chart of the existing arcade cut, not another song.
WITH events(code, slot, versionKey, operationTitle, difficultyTitle) AS (
    VALUES
        ('809', 'AF', 'Zero', 'INSERT', '??'),
        ('809', 'AF', 'NX',   'DELETE', NULL)
)
INSERT INTO _zero_chart_event (code, slot, versionId, operationTitle, difficultyTitle)
SELECT e.code, e.slot, v.versionId, e.operationTitle, e.difficultyTitle
FROM events e JOIN _zero_version v ON v.key = e.versionKey;

CREATE TEMP VIEW _zero_chart_keys AS
SELECT e.code, e.slot, e.versionId, k.labelTitle, k.modeTitle, k.another
FROM _zero_chart_event e JOIN _zero_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP VIEW _zero_chart_tags AS
SELECT code, slot, versionId,
       CASE WHEN code IN ('108', '202') AND slot = 'N' THEN 'EASY' ELSE labelTitle END AS labelTitle,
       'INSERT' AS operationTitle
FROM _zero_chart_keys WHERE labelTitle IS NOT NULL
UNION ALL
SELECT k.code, k.slot, v.versionId, 'EASY', 'DELETE'
FROM _zero_chart_keys k JOIN _zero_version v ON v.key = 'Collection'
WHERE k.code IN ('108', '202') AND k.slot = 'N'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'NORMAL', 'INSERT'
FROM _zero_chart_keys k JOIN _zero_version v ON v.key = 'Collection'
WHERE k.code IN ('108', '202') AND k.slot = 'N'
UNION ALL
SELECT code, slot, versionId, 'ANOTHER', 'INSERT'
FROM _zero_chart_keys WHERE another
UNION ALL
SELECT code, slot, versionId, 'UNLOCK REQUIRED', operationTitle
FROM _zero_chart_event WHERE code = '809' AND slot = 'AF';

CREATE TEMP TABLE _zero_title(
    code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL, PRIMARY KEY (code, languageTitle)
);
INSERT INTO _zero_title SELECT code, 'English', title FROM _zero_track;
INSERT INTO _zero_title VALUES
    ('108', 'Korean', '돌아와'),
    ('202', 'Korean', '싫어'),
    ('730', 'Korean', '딱이야'),
    ('910', 'Korean', '랩교 3막'),
    ('B04', 'Korean', '떠나버려'),
    ('B07', 'Korean', '너너'),
    ('B10', 'Korean', '이터니티'),
    ('B27', 'Korean', '원타임 렉시 리믹스'),
    ('B50', 'Korean', '월드 리믹스'),
    ('B52', 'Korean', '노바소닉 리믹스'),
    ('C13', 'Korean', '올빼미');

CREATE TEMP TABLE _zero_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _zero_track t
LEFT JOIN cut c ON c.internalTitle = t.cutTitle
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _zero_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _zero_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _zero_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, c.creditOrder, c.prefix
FROM _zero_song_ids t JOIN _zero_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY x.gameIdentifier), x.songId, x.gameIdentifier
FROM (
    SELECT t.songId, t.code AS gameIdentifier FROM _zero_song_ids t
    UNION
    SELECT t.songId, e.gameIdentifier FROM _zero_code_event e JOIN _zero_song_ids t USING (code)
) x;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _zero_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE NOT EXISTS (SELECT 1 FROM _zero_code_event e WHERE e.code = t.code)
UNION ALL
SELECT g.songGameIdentifierId, v.versionId, o.operationId, NULL
FROM _zero_code_event e JOIN _zero_song_ids t USING (code)
JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = e.gameIdentifier
JOIN _zero_version v ON v.key = e.versionKey
JOIN operation o ON o.internalTitle = e.operationTitle;

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _zero_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT c.songCategoryId, t.songId, t.debutVersionId
FROM _zero_song_ids t JOIN songCategory c USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm)
       + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _zero_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT b.songBpmId, t.songId, t.debutVersionId
FROM _zero_song_ids t JOIN songBpm b USING (songId);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.code, st.languageTitle), t.songId, l.languageId, st.title
FROM _zero_song_ids t JOIN _zero_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT st.songTitleId, t.songId, st.languageId, t.debutVersionId
FROM _zero_song_ids t JOIN songTitle st USING (songId);

INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard)
       + row_number() OVER (ORDER BY t.code), t.songId, p.path, 0
FROM _zero_song_ids t JOIN _zero_card_path p USING (code);

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _zero_song_ids t JOIN songCard c USING (songId)
LEFT JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, h.description
FROM _zero_song_ids t JOIN _zero_history h USING (code)
LEFT JOIN _zero_version v ON v.key = h.versionKey
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _zero_chart_ids AS
SELECT k.code, k.slot, k.modeTitle, g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code, k.slot) AS chartId
FROM _zero_chart_keys k LEFT JOIN songGameIdentifier g ON g.gameIdentifier = k.code;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _zero_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        -- JKD credits the Zero Nightmare. Exceed 2 and Zero recordings match in two sections and at 299 combo.
        -- https://youtu.be/0tHxdYQyFd8?t=67 and https://youtu.be/vsF_IWFMV_M?t=47
        ('108', 'JKD',      '["NM"]'),
        -- Explicit ANDAMIRO credits in VKIM's descriptions.
        -- 108 Easy/Normal, Hard and early Double: https://youtu.be/64zCcl5rhmY
        -- https://youtu.be/_uf4JVcpKNA and https://youtu.be/J40ghwQK31o
        ('108', 'ANDAMIRO', '["N","H","D"]'),
        ('809', 'ANDAMIRO', '["AF"]'),
        -- C13 Normal/Hard and Freestyle: https://youtu.be/K9Vzv0xkO20 and https://youtu.be/KcFFselVv_U
        ('C13', 'ANDAMIRO', '["N","H","FS"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('108', 'ANDAMIRO', '["C","C2","C3","FS"]'),
        ('202', 'ANDAMIRO', '["N","H","FS","D"]'),
        ('730', 'ANDAMIRO', '["N","H","C","FS","NM","NMP","D","HD"]'),
        ('910', 'ANDAMIRO', '["N","H","C","FS","NM","D"]'),
        ('B04', 'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('B07', 'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('B10', 'ANDAMIRO', '["N","H","C","FS","NM"]'),
        ('B27', 'ANDAMIRO', '["H","C","FS"]'),
        ('B50', 'ANDAMIRO', '["H","C","FS"]'),
        ('B52', 'ANDAMIRO', '["H","C","FS","R","RD"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x CROSS JOIN json_each(x.slots) j
LEFT JOIN _zero_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId,
       CASE WHEN e.code = '809' AND e.slot = 'AF' AND e.operationTitle = 'INSERT'
            THEN 'Unlock condition: Unlock Another Station.' END
FROM _zero_chart_ids c JOIN _zero_chart_event e USING (code, slot)
LEFT JOIN operation o ON o.internalTitle = e.operationTitle
WHERE e.operationTitle IS NOT NULL;

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.difficultyTitle), x.chartId, m.modeId, d.difficultyId
FROM (
    SELECT DISTINCT c.chartId, c.modeTitle, e.difficultyTitle
    FROM _zero_chart_ids c JOIN _zero_chart_event e USING (code, slot)
    WHERE e.difficultyTitle IS NOT NULL
) x
LEFT JOIN mode m ON m.internalTitle = x.modeTitle
LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, e.versionId
FROM _zero_chart_ids c JOIN _zero_chart_event e USING (code, slot)
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY x.chartId, x.labelTitle), x.chartId, l.labelId
FROM (
    SELECT DISTINCT c.chartId, t.labelTitle
    FROM _zero_chart_ids c JOIN _zero_chart_tags t USING (code, slot)
) x
LEFT JOIN label l ON l.internalTitle = x.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _zero_chart_ids c JOIN _zero_chart_tags t USING (code, slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
LEFT JOIN operation o ON o.internalTitle = t.operationTitle;

-- Existing Zero charts: add only the missing mode labels and historical unlocks.
CREATE TEMP TABLE _zero_chart_fix (
    chartId INTEGER PRIMARY KEY, labelTitle TEXT NOT NULL, description TEXT
);
WITH jump(level, labelTitle) AS (
    VALUES
        ('03', 'NORMAL'),
        ('07', 'HARD'),
        ('09', 'CRAZY')
), another(code, description) AS (
    VALUES
        ('814', 'Unlock condition: Clear Mission 20.'),
        ('818', 'Unlock condition: Unlock Another Station.'),
        ('902', 'Unlock condition: Clear Mission 26.'),
        ('C11', 'Unlock condition: Earn enough points to unlock the chart, between the openings of Missions 19 and 20.')
)
INSERT OR ROLLBACK INTO _zero_chart_fix
SELECT c.chartId, j.labelTitle, NULL
FROM songGameIdentifier g JOIN chart c USING (songId)
JOIN chartRatingVersion rv USING (chartId) JOIN chartRating r USING (chartId, chartRatingId)
JOIN mode m ON m.modeId = r.modeId AND m.internalTitle = 'Single'
JOIN difficulty d USING (difficultyId) JOIN jump j ON j.level = d.internalTitle
JOIN _zero_version v ON v.key = 'Zero' AND v.versionId = rv.versionId
WHERE g.gameIdentifier = 'C07'
UNION ALL
SELECT c.chartId, 'UNLOCK REQUIRED', a.description
FROM another a JOIN songGameIdentifier g ON g.gameIdentifier = a.code
JOIN chart c USING (songId) JOIN chartVersion cv USING (chartId)
JOIN _zero_version v ON v.key = 'Zero' AND v.versionId = cv.versionId
WHERE EXISTS (
    SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
    WHERE cl.chartId = c.chartId AND l.internalTitle = 'ANOTHER'
)
UNION ALL
SELECT c.chartId, 'UNLOCK REQUIRED',
       'Unlock condition: Earn enough points to unlock the song, between the openings of Missions 9 and 10.'
FROM songGameIdentifier g JOIN chart c USING (songId) JOIN chartVersion cv USING (chartId)
JOIN _zero_version v ON v.key = 'Zero' AND v.versionId = cv.versionId
JOIN operation o ON o.operationId = cv.operationId AND o.internalTitle = 'INSERT'
WHERE g.gameIdentifier = 'C17';

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY f.chartId), f.chartId, l.labelId
FROM _zero_chart_fix f JOIN label l ON l.internalTitle = f.labelTitle
WHERE NOT EXISTS (
    SELECT 1 FROM chartLabel cl WHERE cl.chartId = f.chartId AND cl.labelId = l.labelId
);

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, v.versionId, o.operationId, NULL
FROM _zero_chart_fix f JOIN chartLabel cl USING (chartId)
JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = f.labelTitle
JOIN _zero_version v ON v.key IN ('Zero', 'NX')
JOIN operation o ON o.internalTitle = CASE WHEN v.key = 'Zero' THEN 'INSERT' ELSE 'DELETE' END;

UPDATE chartVersion
SET internalDescription = (SELECT f.description FROM _zero_chart_fix f WHERE f.chartId = chartVersion.chartId)
WHERE versionId = (SELECT versionId FROM _zero_version WHERE key = 'Zero')
  AND chartId IN (SELECT chartId FROM _zero_chart_fix WHERE description IS NOT NULL);

-- These charts stay active in NX, but their Zero unlock text does not.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _zero_chart_fix f JOIN _zero_version v ON v.key = 'NX'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE f.description IS NOT NULL
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion e WHERE e.chartId = f.chartId AND e.versionId = v.versionId
  );

-- Zero removed these Exceed 2 unlock labels; clear the inherited text as well.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, z.versionId, o.operationId, NULL
FROM chartVersion e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN _zero_version x ON x.key = 'Exceed 2' AND x.versionId = e.versionId
JOIN _zero_version z ON z.key = 'Zero'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE g.gameIdentifier IN ('B18', 'B29', 'B51') AND e.internalDescription LIKE 'Unlock condition:%'
  AND EXISTS (
      SELECT 1 FROM chartLabel cl JOIN label l USING (labelId)
      JOIN chartLabelVersion lv USING (chartLabelId) JOIN operation op USING (operationId)
      WHERE cl.chartId = e.chartId AND l.internalTitle = 'UNLOCK REQUIRED'
        AND lv.versionId = z.versionId AND op.internalTitle = 'DELETE'
  )
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion cv WHERE cv.chartId = e.chartId AND cv.versionId = z.versionId
  );

-- The separately indexed DC04 cut is selectable in Another Station, not mission-only.
UPDATE songVersion
SET internalDescription = 'Zero: selectable in Another Station after unlocking its charts.'
WHERE songId = (SELECT songId FROM songGameIdentifier WHERE gameIdentifier = 'DC04')
  AND versionId = (SELECT versionId FROM _zero_version WHERE key = 'Zero')
  AND internalDescription = 'Zero-NXA: Special/Mission modes only. Zero: unlock condition - pass Mission 15.';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT g.songId, v.versionId, o.operationId, NULL
FROM songGameIdentifier g JOIN _zero_version v ON v.key = 'NX'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE g.gameIdentifier = 'DC04'
  AND NOT EXISTS (
      SELECT 1 FROM songVersion e WHERE e.songId = g.songId AND e.versionId = v.versionId
  );

-- The chart-level Mission 15 notes on DC04 apply to Zero only.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, nx.versionId, o.operationId, NULL
FROM chartVersion e JOIN chart c USING (chartId) JOIN songGameIdentifier g USING (songId)
JOIN _zero_version z ON z.key = 'Zero' AND z.versionId = e.versionId
JOIN _zero_version nx ON nx.key = 'NX'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE g.gameIdentifier = 'DC04' AND e.internalDescription = 'Unlock condition: pass Mission 15.'
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion cv WHERE cv.chartId = e.chartId AND cv.versionId = nx.versionId
  );

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle) + 1, g.songId, l.languageId, 'Jump'
FROM songGameIdentifier g JOIN language l ON l.internalTitle = 'English'
WHERE g.gameIdentifier = 'C07'
  AND NOT EXISTS (
      SELECT 1 FROM songTitle t WHERE t.songId = g.songId AND t.languageId = l.languageId AND t.title = 'Jump'
  );

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT t.songTitleId, t.songId, t.languageId, v.versionId
FROM songGameIdentifier g JOIN songTitle t USING (songId) JOIN language l USING (languageId)
JOIN _zero_version v ON v.key = 'Zero'
WHERE l.internalTitle = 'English'
  AND ((g.gameIdentifier = 'C07' AND t.title = 'Jump')
    OR (g.gameIdentifier = '304' AND t.title = 'With My Lover'));

CREATE TEMP TABLE _zero_bpm_fix AS
WITH fixes(code, bpmMin, bpmMax) AS (
    VALUES
        ('304', 124, 124),
        ('820', 140, 202),
        ('C01', 120, 190),
        ('C07',  96,  96)
)
SELECT b.songId, b.songBpmId
FROM fixes f JOIN songGameIdentifier g ON g.gameIdentifier = f.code
JOIN songBpm b ON b.songId = g.songId AND b.bpmMin = f.bpmMin AND b.bpmMax = f.bpmMax;

UPDATE songBpmVersion
SET songBpmId = (SELECT f.songBpmId FROM _zero_bpm_fix f WHERE f.songId = songBpmVersion.songId)
WHERE versionId = (SELECT versionId FROM _zero_version WHERE key = 'Zero')
  AND songId IN (SELECT songId FROM _zero_bpm_fix);

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT f.songBpmId, f.songId, v.versionId
FROM _zero_bpm_fix f JOIN _zero_version v ON v.key = 'Zero'
WHERE NOT EXISTS (
    SELECT 1 FROM songBpmVersion e WHERE e.songId = f.songId AND e.versionId = v.versionId
);

DROP TABLE _zero_bpm_fix;
DROP TABLE _zero_chart_fix;
DROP TABLE _zero_chart_ids;
DROP TABLE _zero_song_ids;
DROP TABLE _zero_title;
DROP VIEW _zero_chart_tags;
DROP VIEW _zero_chart_keys;
DROP TABLE _zero_chart_event;
DROP VIEW _zero_observed;
DROP TABLE _zero_slot;
DROP TABLE _zero_snapshot;
DROP TABLE _zero_history;
DROP VIEW _zero_credits;
DROP TABLE _zero_code_event;
DROP VIEW _zero_card_path;
DROP TABLE _zero_track;
DROP TABLE _zero_version;
DROP TABLE _zero_chain;
DROP TABLE _zero_release;

COMMIT;
