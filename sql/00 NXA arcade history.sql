-- Iteration 00: backfill missing arcade editions and charts from the NX Absolute catalog audit.
-- Scope: Arcade Station and regular Special Zone (Remix, Full Song, Another).
--
-- Sources:
-- Pump Haven, mix appearances and chart ratings:
-- https://web.archive.org/web/20200220213312/http://www.ph-online.net/html/ph_mixapplist.html
-- https://web.archive.org/web/20200123070009/http://www.ph-online.net/html/ph_songlist1.html
-- https://web.archive.org/web/20200128132832/http://www.ph-online.net/html/ph_songlist2.html
-- https://web.archive.org/web/20200122221553/http://www.ph-online.net/html/ph_songlist3.html
-- https://web.archive.org/web/20200220213317/http://www.ph-online.net/html/ph_songlist4.html
-- Catalogs and Korean titles: NamuWiki and https://en.wikipedia.org/wiki/List_of_Pump_It_Up_songs
-- NX2 USB exclusives: https://m.namu.moe/w/펌프%20잇%20업%20NX2#s-2.5
-- Fiesta full cuts: https://vgost.fandom.com/wiki/Pump_It_Up_Fiesta
-- NXA unlocks: https://www.bmigaming.com/Discontinued/pumpitup-nx-absolute.htm
-- NXA v1.10 INT menu: https://youtu.be/9oKhcCsjunw
-- NXA unlock guide: https://github.com/pumpitupdev/piu-game-docs/blob/main/game/guide/nxa.pdf
-- Forever Love S1: 1st Easy https://youtu.be/xwkdE9Z1zE4 and NXA Normal https://youtu.be/k5kg40zgn9Y
-- F41 unlock conditions: https://youtu.be/6Qt_tYXVqWo and https://youtu.be/WMT_hvfkyoA
-- F57 Crazy unlock (VKIM): https://youtu.be/sKFApZ1lodk
-- Cards: https://pumpout2020.anyhowstep.com/img/card/ and local assets.
-- Astral Song BPM: https://github.com/thedaryen/PIU-Simfiles/blob/main/05%20-%20NX~NX2/%281%29%20E17%20-%20Astral%20Song/E17%20-%20Astral%20Song.ssc
-- Chart credits (Step Artist): https://www.youtube.com/@vkimroyal and BOSS_PIUVN Pump It Up Team.
-- BOSS_PIUVN credits: https://youtu.be/w5EexYN5FpM, https://youtu.be/gZPT0FUfSwg, https://youtu.be/q00bCCi8UwM
-- JKD's chart list: https://m.blog.naver.com/pumpddr1/220106010463
--
-- Apply once to the original database: sqlite3 -bail DATABASE < FILE
-- To retry, start again from a clean copy of the previous database.

BEGIN IMMEDIATE;

CREATE TEMP TABLE _nxa_release(key TEXT PRIMARY KEY, mixTitle TEXT NOT NULL, versionTitle TEXT NOT NULL);
INSERT INTO _nxa_release VALUES
    ('1st',        'The 1st Dance Floor',   'default'),
    ('2nd',        '2nd Ultimate Remix',    'default'),
    ('Collection', 'The Collection',        'default'),
    ('Perfect',    'The Perfect Collection','default'),
    ('Extra',      'Extra',                 'default'),
    ('Premiere',   'The Premiere',          'default'),
    ('PREX',       'The Prex',              'default'),
    ('Rebirth',    'The Rebirth',           'default'),
    ('Premiere 2', 'The Premiere 2',        'default'),
    ('PREX 2',     'The Prex 2',            'default'),
    ('Premiere 3', 'The Premiere 3',        'default'),
    ('PREX 3',     'The Prex 3',            'default'),
    ('Exceed',     'Exceed',                'default'),
    ('Exceed 2',   'Exceed 2',              'default'),
    ('Zero',       'Zero',                  'default'),
    ('NX',         'NX / New Xenesis',      '1.05'),
    ('NX 1.08',    'NX / New Xenesis',      '1.08'),
    ('NX2',        'NX2 / Next Xenesis',    'default'),
    ('NXA',        'NX Absolute',           'default'),
    ('Fiesta',     'Fiesta',                'v1.01');

CREATE TEMP TABLE _nxa_chain AS
WITH RECURSIVE ancestors(versionId, parentVersionId, depth) AS (
    SELECT v.versionId, v.parentVersionId, 0
    FROM version v JOIN mix m USING (mixId)
    WHERE m.internalTitle = 'Fiesta' AND v.internalTitle = 'v1.01'
    UNION ALL
    SELECT v.versionId, v.parentVersionId, a.depth + 1
    FROM ancestors a JOIN version v ON v.versionId = a.parentVersionId
)
SELECT versionId, -depth AS position FROM ancestors;

CREATE TEMP TABLE _nxa_version(key TEXT PRIMARY KEY, versionId INTEGER NOT NULL, position INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _nxa_version
SELECT r.key, v.versionId, c.position
FROM _nxa_release r
LEFT JOIN mix m ON m.internalTitle = r.mixTitle
LEFT JOIN version v ON v.mixId = m.mixId AND v.internalTitle = r.versionTitle
LEFT JOIN _nxa_chain c USING (versionId);

CREATE TEMP TABLE _nxa_track(
    code TEXT PRIMARY KEY, title TEXT NOT NULL, cutTitle TEXT NOT NULL,
    categoryTitle TEXT NOT NULL, bpm REAL NOT NULL, debut TEXT NOT NULL,
    artists TEXT NOT NULL
);
INSERT INTO _nxa_track VALUES
    ('103', 'Forever Love',                              'Arcade',    'K-POP',       138,    '1st',      '["Fin.K.L"]'),
    ('507', 'Come Back to Me',                           'Arcade',    'K-POP',       116.4,  'Perfect',  '["DEUX"]'),
    ('919', 'Lazenca, Save Us',                          'Arcade',    'K-POP',        85.1,  'Extra',    '["N.EX.T"]'),
    ('B01', 'Greenhorn',                                 'Arcade',    'K-POP',       109,    'Exceed 2', '["LEXY"]'),
    ('B05', 'Drunken in Melody',                         'Arcade',    'K-POP',        94.3,  'Exceed 2', '["Eun Ji Won"]'),
    ('D24', 'Throw ''Em Up',                             'Arcade',    'WORLD MUSIC', 100.2,  'NX',       '["Andrew Kim"]'),
    ('E06', 'Nice to Meet You',                          'Arcade',    'K-POP',       117,    'NX2',      '["Bae Chi Gi"]'),
    ('E08', 'Get My Phone Call',                         'Arcade',    'K-POP',       113,    'NX2',      '["Mina"]'),
    ('E09', 'Shiny Day',                                 'Arcade',    'K-POP',       106,    'NX2',      '["Joanne"]'),
    ('E10', 'A.U Ready?',                                'Arcade',    'K-POP',        94,    'NX2',      '["Gil Gun"]'),
    ('E11', 'V.I.P.',                                    'Arcade',    'K-POP',       112,    'NX2',      '["Bada"]'),
    ('E14', 'It''s My Business',                         'Arcade',    'K-POP',       200,    'NX2',      '["Taiji Boys"]'),
    ('E15', 'You Fall in Me',                            'Arcade',    'K-POP',       152,    'NX2',      '["No Brain"]'),
    ('E16', 'A Maelstrom',                               'Arcade',    'K-POP',       102,    'NX2',      '["Pia"]'),
    ('E17', 'Astral Song',                               'Arcade',    'K-POP',       180,    'NX2',      '["Crying Nut"]'),
    ('E18', 'No Despair',                                'Arcade',    'K-POP',       160,    'NX2',      '["Hot Potato"]'),
    ('E19', 'Compunction',                               'Arcade',    'K-POP',       133,    'NX2',      '["May"]'),
    ('E21', 'Come Back Home',                            'Arcade',    'K-POP',        93,    'NX2',      '["Taiji Boys"]'),
    ('E22', 'Feel the Soul',                             'Arcade',    'K-POP',        93.54, 'NX2',      '["Seo Taiji"]'),
    ('E31', 'Tell Me',                                   'Arcade',    'K-POP',       127,    'NX2',      '["Wonder Girls"]'),
    ('E54', 'NX2 K-Pop Remix 1',                         'Remix',     'K-POP',       136,    'NX2',      '["U;Nee","Duke","D.O"]'),
    ('E55', 'NX2 K-Hip Hop Remix',                       'Remix',     'K-POP',       110,    'NX2',      '["Eun Ji Won","Dynamic Duo"]'),
    ('E57', 'NX2 K-Pop Remix 2',                         'Remix',     'K-POP',       117,    'NX2',      '["Mina","Bae Chi Gi"]'),
    ('E60', 'NX2 Diva Remix',                            'Remix',     'K-POP',       120,    'NX2',      '["Joanne","Bada"]'),
    ('E72', 'Come Back Home',                            'Full Song', 'K-POP',        93,    'NX2',      '["Taiji Boys"]'),
    ('E74', 'V.I.P.',                                    'Full Song', 'K-POP',       112,    'NX2',      '["Bada"]'),
    ('E77', 'Tell Me',                                   'Full Song', 'K-POP',       127,    'NX2',      '["Wonder Girls"]'),
    ('F36', 'YG Remix',                                  'Remix',     'K-POP',       102,    'NXA',      '["BIGBANG","Perry"]'),
    ('F39', 'NXA Hip-Hop Mix',                           'Remix',     'WORLD MUSIC', 108,    'NXA',      '["DJ Missill","Gyfted"]'),
    ('F41', 'Mr. Fire Fighter Falls in Love With Me',    'Remix',     'K-POP',       158,    'NXA',      '["Spooky Banana","No Brain"]'),
    ('F42', 'J Knows That Old Bong',                     'Remix',     'ORIGINAL',    130,    'NXA',      '["BanYa Production"]'),
    ('F45', 'msgoon RMX pt. 2',                          'Remix',     'ORIGINAL',    105,    'NXA',      '["msgoon"]'),
    ('F57', 'Come On!',                                  'Full Song', 'WORLD MUSIC', 140,    'NXA',      '["Lee Jeong Hyun"]'),
    ('F58', 'Chocolate',                                 'Full Song', 'K-POP',       130,    'NXA',      '["Banana Girl"]'),
    ('F62', 'U',                                         'Full Song', 'WORLD MUSIC', 115,    'NXA',      '["Super Junior M"]'),
    ('F63', 'Change Myself',                             'Full Song', 'WORLD MUSIC', 104.5,  'NXA',      '["Wang Leehom"]');

CREATE TEMP TABLE _nxa_already_applied(code TEXT);
CREATE TEMP TRIGGER _nxa_stop BEFORE INSERT ON _nxa_already_applied
BEGIN
    SELECT RAISE(ROLLBACK, 'NXA backfill: song codes already exist; use the previous database');
END;
INSERT INTO _nxa_already_applied
SELECT t.code FROM _nxa_track t JOIN songGameIdentifier g ON upper(g.gameIdentifier) = t.code LIMIT 1;
DROP TABLE _nxa_already_applied;

CREATE TEMP VIEW _nxa_credits AS
SELECT t.code, j.value AS title, j.key AS creditOrder,
       CASE WHEN j.key = 0 THEN '' WHEN j.key = 1 AND json_array_length(t.artists) = 3
            THEN '/' ELSE '&' END AS prefix
FROM _nxa_track t, json_each(t.artists) j;

CREATE TEMP TABLE _nxa_history(
    code TEXT NOT NULL, release TEXT NOT NULL, operationTitle TEXT NOT NULL,
    description TEXT, PRIMARY KEY (code, release)
);
INSERT INTO _nxa_history
SELECT code, debut, 'INSERT', CASE WHEN code = 'E18' THEN 'NX2: requires USB.' END
FROM _nxa_track;

INSERT INTO _nxa_history VALUES
    ('103', '2nd',        'DELETE', NULL),
    ('103', 'Collection', 'REVIVE', NULL),
    ('103', 'Rebirth',    'DELETE', NULL),
    ('103', 'PREX 2',     'REVIVE', NULL),
    ('103', 'Premiere 3', 'DELETE', NULL),
    ('103', 'Exceed 2',   'REVIVE', NULL),
    ('507', 'Extra',      'DELETE', NULL),
    ('507', 'Premiere',   'REVIVE', NULL),
    ('507', 'Rebirth',    'DELETE', NULL),
    ('507', 'Premiere 2', 'REVIVE', NULL),
    ('507', 'PREX 2',     'DELETE', NULL),
    ('507', 'PREX 3',     'REVIVE', NULL),
    ('507', 'Zero',       'DELETE', NULL),
    ('507', 'NX',         'REVIVE', NULL),
    ('919', 'Premiere',   'DELETE', NULL),
    ('919', 'PREX',       'REVIVE', NULL),
    ('919', 'Rebirth',    'DELETE', NULL),
    ('919', 'PREX 2',     'REVIVE', NULL),
    ('919', 'Premiere 3', 'DELETE', NULL),
    ('919', 'NX',         'REVIVE', NULL),
    ('D24', 'NXA',        'DELETE', 'NXA: WorldMax only'),
    ('E18', 'NXA',        'EXISTS', NULL),
    ('E55', 'NXA',        'DELETE', NULL);

-- Fiesta v1.01 is the first Fiesta version in the database.
INSERT INTO _nxa_history
SELECT code, 'Fiesta', 'DELETE',
       CASE WHEN code = 'E14' THEN 'Mission Zone only' END
FROM _nxa_track WHERE code NOT IN ('D24', 'E55');

CREATE TEMP TABLE _nxa_snapshot(
    code TEXT NOT NULL, release TEXT NOT NULL,
    easy TEXT, normal TEXT, hard TEXT, crazy TEXT, freestyle TEXT, nightmare TEXT,
    anotherHard TEXT, anotherCrazy TEXT, anotherFreestyle TEXT, anotherNightmare TEXT,
    PRIMARY KEY (code, release)
);

-- Ratings carry forward between observed snapshots. NX's first skull maps to
-- level 15; PREX 3's unnumbered Nightmare maps to '??'.
INSERT INTO _nxa_snapshot (code, release, easy, normal, hard, crazy, freestyle, nightmare) VALUES
    ('103', '1st',       1, NULL, NULL, NULL, NULL, NULL),
    ('103', 'Exceed 2', NULL, 1, NULL, NULL, NULL, NULL),
    ('103', 'Zero',     NULL, 1, NULL, NULL, NULL, 11),
    ('103', 'NX',       NULL, 1, NULL, NULL, NULL, 13),
    ('507', 'Perfect',  NULL, 2,  4,  3, 4, NULL),
    ('507', 'PREX 3',   NULL, NULL, NULL, 3, 4, '??'),
    ('507', 'Exceed',   NULL, 2,  5, 10, 5, 11),
    ('507', 'Exceed 2', NULL, 2,  5, 10, 6, 11),
    ('507', 'NX',       NULL, 2,  5, 11, 6, 13),
    ('919', 'Extra',    NULL, 2,  4, NULL, 4, NULL),
    ('919', 'NX',       NULL, 2,  5, NULL, 5, NULL),
    ('B01', 'Exceed 2', NULL, 1,  4, 13, 5, 15),
    ('B01', 'Zero',     NULL, 1,  4, 13, 5, 15),
    ('B01', 'NX',       NULL, 2,  4, 13, 5, 15),
    ('B05', 'Exceed 2', NULL, 3,  6, 10, 5, 11),
    ('B05', 'Zero',     NULL, 3,  6, NULL, 5, NULL),
    ('B05', 'NX',       NULL, 2,  5, NULL, 5, NULL),
    ('D24', 'NX',       NULL, 2,  5, 14, 5, 15);

-- NX2/NXA: N, H, C, FS, NM, plus Another H/C/FS/NM on the parent Arcade edition.
INSERT INTO _nxa_snapshot
    (code, release, normal, hard, crazy, freestyle, nightmare,
     anotherHard, anotherCrazy, anotherFreestyle, anotherNightmare)
VALUES
    ('103', 'NX2',   1,NULL,NULL,NULL,13, NULL,NULL,NULL,NULL),
    ('507', 'NX2',   2, 5,11, 6,13, NULL,NULL,NULL,NULL),
    ('919', 'NX2',   2, 5,NULL,5,NULL, NULL,NULL,NULL,NULL),
    ('B01', 'NX2',   2, 4,13, 5,15, NULL,NULL,NULL,NULL),
    ('B05', 'NX2',   2, 5,NULL,5,NULL, NULL,NULL,NULL,NULL),
    ('D24', 'NX2',   2, 5,14, 5,15, NULL,NULL,NULL,NULL),
    ('E06', 'NX2',   2, 5,14, 5,14, NULL,NULL,NULL,NULL),
    ('E08', 'NX2',   1, 5,13, 5,14, NULL,NULL,NULL,NULL),
    ('E09', 'NX2',   3, 5,13, 4,14, NULL,NULL,NULL,NULL),
    ('E10', 'NX2',   2, 5,10, 5,12, NULL,NULL,12,15),
    ('E11', 'NX2',   3, 5,11, 5,13, NULL,NULL,NULL,NULL),
    ('E14', 'NX2',   3,10,20,13,21, NULL,10,NULL,14),
    ('E15', 'NX2',   2, 6,17, 8,16, NULL,16,NULL,18),
    ('E16', 'NX2',   3, 5,16, 5,18, NULL,NULL,NULL,NULL),
    ('E17', 'NX2',   4, 9,15, 9,17, NULL,NULL,NULL,NULL),
    ('E18', 'NX2',   1, 6,18, 8,20, NULL,NULL,NULL,NULL),
    ('E19', 'NX2',   2, 6,16, 4,17, NULL,NULL,NULL,NULL),
    ('E21', 'NX2',   1, 4,NULL,4,NULL, NULL,NULL,NULL,NULL),
    ('E22', 'NX2',   3, 9,18, 4,20, NULL,NULL,NULL,NULL),
    ('E31', 'NX2',   2, 5,14, 5,16, NULL,NULL,NULL,NULL),
    ('E54', 'NX2', NULL,8,15, 9,16, NULL,NULL,NULL,NULL),
    ('E55', 'NX2', NULL,7,14,NULL,15, NULL,NULL,NULL,NULL),
    ('E57', 'NX2', NULL,7,NULL,NULL,14, NULL,NULL,NULL,NULL),
    ('E60', 'NX2', NULL,4,12, 5,NULL, NULL,NULL,NULL,NULL),
    ('E72', 'NX2',   1, 4,NULL,4,NULL, NULL,NULL,NULL,NULL),
    ('E74', 'NX2',   2, 6,NULL,6,NULL, NULL,NULL,NULL,NULL),
    ('E77', 'NX2', NULL,5,NULL,5,NULL, NULL,NULL,NULL,NULL),
    ('103', 'NXA',   1,NULL,NULL,NULL,13, NULL,NULL,NULL,NULL),
    ('507', 'NXA',   2, 5,11, 6,13, NULL,NULL,NULL,NULL),
    ('919', 'NXA',   3, 6,NULL,5,NULL, NULL,NULL,NULL,NULL),
    ('B01', 'NXA',   2, 4,13, 5,13, NULL,NULL,NULL,NULL),
    ('B05', 'NXA',   3, 5,NULL,5,NULL, NULL,NULL,NULL,NULL),
    ('E06', 'NXA',   2, 5,14, 5,14, NULL,NULL,NULL,NULL),
    ('E08', 'NXA',   1, 5,13, 5,14, NULL,NULL,NULL,NULL),
    ('E09', 'NXA',   3, 5,13, 4,14, NULL,NULL,NULL,NULL),
    ('E10', 'NXA',   1, 5,10, 5,12, NULL,NULL,13,16),
    ('E11', 'NXA',   3, 5,11, 5,15, NULL,NULL,NULL,NULL),
    ('E14', 'NXA',   3,11,20,13,21, NULL,14,NULL,17),
    ('E15', 'NXA',   2, 6,16, 8,16, NULL,16,NULL,17),
    ('E16', 'NXA',   2, 5,16, 5,19, NULL,NULL,NULL,NULL),
    ('E17', 'NXA',   3, 7,15, 8,17, NULL,NULL,NULL,NULL),
    ('E18', 'NXA',   2, 6,19, 8,21, NULL,NULL,NULL,NULL),
    ('E19', 'NXA',   2, 6,16, 4,17, NULL,NULL,NULL,NULL),
    ('E21', 'NXA',   1, 4,NULL,4,NULL, NULL,NULL,NULL,NULL),
    ('E22', 'NXA',   2, 7,17, 4,18, NULL,NULL,NULL,NULL),
    ('E31', 'NXA',   1, 5,12, 5,14, NULL,NULL,NULL,NULL),
    ('E54', 'NXA', NULL,6,13, 7,16, NULL,NULL,NULL,NULL),
    ('E57', 'NXA', NULL,5,NULL,NULL,15, NULL,NULL,NULL,NULL),
    ('E60', 'NXA', NULL,4, 9, 5,NULL, NULL,NULL,NULL,NULL),
    ('E72', 'NXA',   1, 3,NULL,4,NULL, NULL,NULL,NULL,NULL),
    ('E74', 'NXA',   1, 4,NULL,4,NULL, NULL,NULL,NULL,NULL),
    ('E77', 'NXA', NULL,2,NULL,3,NULL, NULL,NULL,NULL,NULL),
    ('F36', 'NXA', NULL,5,NULL,6,15, NULL,NULL,NULL,NULL),
    ('F39', 'NXA', NULL,6,13, 4,NULL, NULL,NULL,NULL,NULL),
    ('F41', 'NXA', NULL,8,15, 9,NULL, NULL,NULL,NULL,NULL),
    ('F42', 'NXA', NULL,8,17,NULL,18, NULL,NULL,NULL,NULL),
    ('F45', 'NXA', NULL,5,16, 5,NULL, NULL,NULL,NULL,NULL),
    ('F57', 'NXA', NULL,6,14, 6,NULL, NULL,NULL,NULL,NULL),
    ('F58', 'NXA', NULL,6,15, 8,NULL, NULL,NULL,NULL,NULL),
    ('F62', 'NXA', NULL,3,15, 3,NULL, NULL,NULL,NULL,NULL),
    ('F63', 'NXA', NULL,3,14, 3,NULL, NULL,NULL,NULL,NULL);

CREATE TEMP TABLE _nxa_slot(key TEXT PRIMARY KEY, labelTitle TEXT NOT NULL, modeTitle TEXT NOT NULL, another INTEGER NOT NULL);
INSERT INTO _nxa_slot VALUES
    ('E',  'EASY',      'Single', 0),
    ('N',  'NORMAL',    'Single', 0),
    ('H',  'HARD',      'Single', 0),
    ('C',  'CRAZY',     'Single', 0),
    ('FS', 'FREESTYLE', 'Double', 0),
    ('NM', 'NIGHTMARE', 'Double', 0),
    ('AH', 'HARD',      'Single', 1),
    ('AC', 'CRAZY',     'Single', 1),
    ('AF', 'FREESTYLE', 'Double', 1),
    ('AN', 'NIGHTMARE', 'Double', 1);

CREATE TEMP VIEW _nxa_observed AS
-- Forever Love's Easy and Arcade Normal use the same steps.
SELECT x.code, x.release, CASE WHEN x.code = '103' AND k.key = 'N' THEN 'E' ELSE k.key END AS slot, k.another,
       CASE WHEN x.level = '??' THEN x.level ELSE printf('%02d', CAST(x.level AS INTEGER)) END AS difficultyTitle
FROM (
    SELECT *, CASE key
        WHEN 'E' THEN easy WHEN 'N' THEN normal WHEN 'H' THEN hard WHEN 'C' THEN crazy
        WHEN 'FS' THEN freestyle WHEN 'NM' THEN nightmare WHEN 'AH' THEN anotherHard
        WHEN 'AC' THEN anotherCrazy WHEN 'AF' THEN anotherFreestyle WHEN 'AN' THEN anotherNightmare
    END AS level
    FROM _nxa_snapshot CROSS JOIN _nxa_slot
) x JOIN _nxa_slot k USING (key)
WHERE x.level IS NOT NULL;

-- Reuse chart slots across releases unless a replacement is documented.
CREATE TEMP TABLE _nxa_chart_state AS
WITH states AS (
    SELECT t.code, c.versionId, c.position,
           (SELECT h.operationTitle FROM _nxa_history h JOIN _nxa_version v ON v.key = h.release
            WHERE h.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS operationTitle,
           (SELECT s.release FROM _nxa_snapshot s JOIN _nxa_version v ON v.key = s.release
            WHERE s.code = t.code AND v.position <= c.position ORDER BY v.position DESC LIMIT 1) AS snapshot
    FROM _nxa_track t CROSS JOIN _nxa_chain c
)
SELECT s.code, s.versionId, s.position, k.key AS slot, o.difficultyTitle
FROM states s CROSS JOIN _nxa_slot k
LEFT JOIN _nxa_observed o ON o.code = s.code AND o.release = s.snapshot AND o.slot = k.key
                         AND s.operationTitle IN ('INSERT', 'REVIVE', 'EXISTS');

CREATE TEMP TABLE _nxa_chart_event AS
WITH transitions AS (
    SELECT *,
           lag(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position) AS previous,
           count(difficultyTitle) OVER (PARTITION BY code, slot ORDER BY position
                                        ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS seen
    FROM _nxa_chart_state
)
SELECT code, versionId, position, slot,
       CASE WHEN difficultyTitle IS NULL AND previous IS NOT NULL THEN 'DELETE'
            WHEN difficultyTitle IS NOT NULL AND previous IS NULL THEN
                 CASE WHEN seen = 0 THEN 'INSERT' ELSE 'REVIVE' END END AS operationTitle,
       CASE WHEN difficultyTitle IS NOT NULL AND difficultyTitle IS NOT previous THEN difficultyTitle END AS difficultyTitle
FROM transitions
WHERE difficultyTitle IS NOT previous;

-- F32: Hard 12 in NXA only.
INSERT INTO _nxa_chart_event
SELECT 'F32', versionId, position, 'H', 'INSERT', '12' FROM _nxa_version WHERE key = 'NXA'
UNION ALL
SELECT 'F32', versionId, position, 'H', 'DELETE', NULL FROM _nxa_version WHERE key = 'Fiesta';

CREATE TEMP VIEW _nxa_chart_keys AS
SELECT e.code, e.slot, e.versionId, k.labelTitle, k.modeTitle, k.another
FROM _nxa_chart_event e JOIN _nxa_slot k ON k.key = e.slot WHERE e.operationTitle = 'INSERT';

CREATE TEMP VIEW _nxa_chart_tags AS
SELECT code, slot, versionId, labelTitle, 'INSERT' AS operationTitle FROM _nxa_chart_keys
UNION ALL
SELECT k.code, k.slot, v.versionId, 'EASY', 'DELETE'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code = '103' AND k.slot = 'E' AND v.key = 'Exceed 2'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'NORMAL', 'INSERT'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code = '103' AND k.slot = 'E' AND v.key = 'Exceed 2'
UNION ALL
SELECT code, slot, versionId, 'ANOTHER', 'INSERT' FROM _nxa_chart_keys WHERE another
UNION ALL
SELECT k.code, k.slot, v.versionId, 'KOREA EXCLUSIVE', 'INSERT'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code IN ('E31', 'E77') AND v.key = 'NX2'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'KOREA EXCLUSIVE', 'DELETE'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code IN ('E31', 'E77') AND v.key = 'NXA'
UNION ALL
SELECT code, slot, versionId, 'UNLOCK REQUIRED', 'INSERT'
FROM _nxa_chart_keys
WHERE code IN ('E18', 'F36', 'F39', 'F41', 'F42', 'F45', 'F57', 'F62', 'F63')
UNION ALL
SELECT k.code, k.slot, v.versionId, 'UNLOCK REQUIRED', 'DELETE'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code = 'E18' AND v.key = 'NXA'
UNION ALL
SELECT k.code, k.slot, v.versionId, 'UNLOCK REQUIRED', 'DELETE'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE v.key = 'Fiesta'
  AND k.code IN ('F41', 'F57')
UNION ALL
SELECT k.code, k.slot, v.versionId, k.labelTitle, 'DELETE'
FROM _nxa_chart_keys k CROSS JOIN _nxa_version v
WHERE k.code = 'F32' AND k.slot = 'H' AND v.key = 'Fiesta';

CREATE TEMP TABLE _nxa_title(code TEXT NOT NULL, languageTitle TEXT NOT NULL, title TEXT NOT NULL,
                             PRIMARY KEY (code, languageTitle));
INSERT INTO _nxa_title SELECT code, 'English', title FROM _nxa_track;
INSERT INTO _nxa_title VALUES
    ('103', 'Korean', '영원한 사랑'),
    ('507', 'Korean', '나를 돌아봐'),
    ('919', 'Korean', '라젠카 세이브 어스'),
    ('B01', 'Korean', '애송이'),
    ('B05', 'Korean', '만취 인 멜로디'),
    ('D24', 'Korean', '쓰로움 업'),
    ('E06', 'Korean', '반갑습니다'),
    ('E08', 'Korean', '전화받아'),
    ('E09', 'Korean', '햇살 좋은 날'),
    ('E10', 'Korean', '아 유 레디?'),
    ('E11', 'Korean', 'V.I.P.'),
    ('E14', 'Korean', '내 맘이야'),
    ('E15', 'Korean', '넌 내게 반했어'),
    ('E16', 'Korean', '소용돌이'),
    ('E17', 'Korean', '신기한 노래'),
    ('E18', 'Korean', '좌절금지'),
    ('E19', 'Korean', '후회'),
    ('E21', 'Korean', '컴 백 홈'),
    ('E22', 'Korean', '필 더 소울'),
    ('E31', 'Korean', '텔미'),
    ('E54', 'Korean', 'NX2 가요 리믹스 1'),
    ('E55', 'Korean', 'NX2 힙합 리믹스'),
    ('E57', 'Korean', 'NX2 가요 리믹스 2'),
    ('E60', 'Korean', 'NX2 디바 리믹스'),
    ('E72', 'Korean', '컴 백 홈'),
    ('E74', 'Korean', 'V.I.P.'),
    ('E77', 'Korean', '텔미'),
    ('F36', 'Korean', 'YG 리믹스'),
    ('F39', 'Korean', 'NXA 힙합 믹스'),
    ('F41', 'Korean', '소방관 아저씨는 내게 반했어'),
    ('F42', 'Korean', '제이 노우즈 댓 올드 봉'),
    ('F45', 'Korean', '엠.에스.군 리믹스 파트.2'),
    ('F57', 'Korean', '와'),
    ('F58', 'Korean', '초콜릿'),
    ('F62', 'Korean', '유'),
    ('F63', 'Korean', '체인지 마이 셀프');

CREATE TEMP TABLE _nxa_song_ids AS
SELECT t.*, c.cutId, cat.categoryId, v.versionId AS debutVersionId,
       (SELECT max(songId) FROM song) + row_number() OVER (ORDER BY t.code) AS songId
FROM _nxa_track t
LEFT JOIN cut c ON c.internalTitle = t.cutTitle
LEFT JOIN category cat ON cat.internalTitle = t.categoryTitle
LEFT JOIN _nxa_version v ON v.key = t.debut;

INSERT INTO artist (artistId, internalTitle)
SELECT (SELECT max(artistId) FROM artist) + row_number() OVER (ORDER BY x.title), x.title
FROM (SELECT DISTINCT title FROM _nxa_credits) x
WHERE NOT EXISTS (SELECT 1 FROM artist WHERE lower(internalTitle) = lower(x.title));

-- KOREA EXCLUSIVE follows the existing regional chart-label convention.
INSERT INTO label (labelId, internalTitle, sortOrder, description)
SELECT (SELECT max(labelId) + 1 FROM label), 'KOREA EXCLUSIVE',
       (SELECT sortOrder + 1 FROM label WHERE internalTitle = 'PHILIPPINES EXCLUSIVE'), ''
WHERE NOT EXISTS (SELECT 1 FROM label WHERE internalTitle = 'KOREA EXCLUSIVE');

INSERT INTO song (songId, cutId, internalTitle)
SELECT songId, cutId, title FROM _nxa_song_ids;

INSERT INTO songArtist (songId, artistId, sortOrder, prefix)
SELECT t.songId, a.artistId, c.creditOrder, c.prefix
FROM _nxa_song_ids t JOIN _nxa_credits c USING (code)
LEFT JOIN artist a ON lower(a.internalTitle) = lower(c.title);

INSERT INTO songGameIdentifier (songGameIdentifierId, songId, gameIdentifier)
SELECT (SELECT max(songGameIdentifierId) FROM songGameIdentifier)
       + row_number() OVER (ORDER BY code), songId, code
FROM _nxa_song_ids;

INSERT INTO songGameIdentifierVersion (songGameIdentifierId, versionId, operationId, internalDescription)
SELECT g.songGameIdentifierId, t.debutVersionId, o.operationId, NULL
FROM _nxa_song_ids t JOIN songGameIdentifier g ON g.songId = t.songId AND g.gameIdentifier = t.code
LEFT JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songCategory (songCategoryId, songId, categoryId)
SELECT (SELECT max(songCategoryId) FROM songCategory)
       + row_number() OVER (ORDER BY code), songId, categoryId
FROM _nxa_song_ids;

INSERT INTO songCategoryVersion (songCategoryId, songId, versionId)
SELECT sc.songCategoryId, t.songId, t.debutVersionId
FROM _nxa_song_ids t JOIN songCategory sc USING (songId);

INSERT INTO songBpm (songBpmId, songId, bpmMin, bpmMax)
SELECT (SELECT max(songBpmId) FROM songBpm)
       + row_number() OVER (ORDER BY code), songId, bpm, bpm
FROM _nxa_song_ids;

INSERT INTO songBpmVersion (songBpmId, songId, versionId)
SELECT sb.songBpmId, t.songId, t.debutVersionId
FROM _nxa_song_ids t JOIN songBpm sb USING (songId);

INSERT INTO songTitle (songTitleId, songId, languageId, title)
SELECT (SELECT max(songTitleId) FROM songTitle)
       + row_number() OVER (ORDER BY t.code, st.languageTitle), t.songId, l.languageId, st.title
FROM _nxa_song_ids t JOIN _nxa_title st USING (code)
LEFT JOIN language l ON l.internalTitle = st.languageTitle;

INSERT INTO songTitleVersion (songTitleId, songId, languageId, versionId)
SELECT st.songTitleId, t.songId, st.languageId, t.debutVersionId
FROM _nxa_song_ids t JOIN songTitle st USING (songId);

-- Forever Love has its own filename because 103.png belongs to X-Rave.
INSERT INTO songCard (songCardId, songId, path, sortOrder)
SELECT (SELECT max(songCardId) FROM songCard) + row_number() OVER (ORDER BY code),
       songId, '/img/card/' || CASE WHEN code = '103' THEN 'NXA_Forever_Love' ELSE code END || '.png', 0
FROM _nxa_song_ids;

INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, t.debutVersionId, o.operationId, NULL
FROM _nxa_song_ids t JOIN songCard c USING (songId)
LEFT JOIN operation o ON o.internalTitle = 'INSERT';

INSERT INTO songVersion (songId, versionId, operationId, internalDescription)
SELECT t.songId, v.versionId, o.operationId, h.description
FROM _nxa_song_ids t JOIN _nxa_history h USING (code)
LEFT JOIN _nxa_version v ON v.key = h.release
LEFT JOIN operation o ON o.internalTitle = h.operationTitle;

CREATE TEMP TABLE _nxa_chart_ids AS
SELECT k.code, k.slot, k.modeTitle, g.songId,
       (SELECT max(chartId) FROM chart) + row_number() OVER (ORDER BY k.code = 'F32', k.code, k.slot) AS chartId
FROM _nxa_chart_keys k JOIN songGameIdentifier g ON g.gameIdentifier = k.code;

INSERT INTO chart (chartId, songId)
SELECT chartId, songId FROM _nxa_chart_ids;

WITH credits(code, stepmakerTitle, slots) AS (
    VALUES
        ('D24', 'Overdeath',    '["N","FS"]'),
        ('D24', 'AHGOO',        '["H"]'),
        ('D24', 'WING',         '["C","NM"]'),
        ('E06', 'MSGOON',       '["N","C","FS"]'),
        ('E06', 'EHNE',         '["H","NM"]'),
        ('E08', 'MSGOON',       '["N","H","C","FS","NM"]'),
        ('E09', 'BOMB',         '["N","H","FS"]'),
        ('E09', 'Rune',         '["C"]'),
        ('E09', 'EHNE',         '["NM"]'),
        ('E10', 'Rune',         '["N","H","C","FS","NM"]'),
        ('E10', 'EHNE',         '["AF","AN"]'),
        ('E11', 'Overdeath',    '["N"]'),
        ('E11', 'HIDDEN PARTS', '["H"]'),
        ('E11', 'YASANGMA',     '["C","NM"]'),
        ('E11', 'BOMB',         '["FS"]'),
        ('E14', 'BPM',          '["N","H","C","FS","NM"]'),
        ('E15', 'JKD',          '["N","H","C","FS","NM"]'),
        ('E16', 'MSGOON',       '["N","H","C","FS","NM"]'),
        ('E17', 'Rune',         '["N","H","C","FS","NM"]'),
        ('E18', 'MSGOON',       '["N","H","C","FS","NM"]'),
        ('E19', 'JKD',          '["N","H","C","FS","NM"]'),
        ('E21', 'MSGOON',       '["N","H","FS"]'),
        ('E22', 'EHNE',         '["N","H","C","FS","NM"]'),
        ('E31', 'YASANGMA',     '["N","H"]'),
        ('E31', 'Rune',         '["C"]'),
        ('E31', 'MSGOON',       '["FS","NM"]'),
        ('E54', 'EHNE',         '["H","C","FS","NM"]'),
        ('E57', 'EHNE',         '["H","NM"]'),
        -- Explicit ANDAMIRO credits from the source descriptions.
        ('103', 'ANDAMIRO',     '["E","NM"]'),
        ('B01', 'ANDAMIRO',     '["C","NM"]'),
        ('B05', 'ANDAMIRO',     '["N","H","C","FS","NM"]'),
        ('E14', 'ANDAMIRO',     '["AC","AN"]'),
        ('E15', 'ANDAMIRO',     '["AC","AN"]'),
        ('E55', 'ANDAMIRO',     '["H","C","NM"]'),
        ('E60', 'ANDAMIRO',     '["H","C","FS"]'),
        ('E72', 'ANDAMIRO',     '["N","H","FS"]'),
        ('E74', 'ANDAMIRO',     '["N","H","FS"]'),
        ('E77', 'ANDAMIRO',     '["H","FS"]'),
        ('F32', 'ANDAMIRO',     '["H"]'),
        ('F36', 'ANDAMIRO',     '["H","FS","NM"]'),
        ('F39', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F41', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F42', 'ANDAMIRO',     '["H","C","NM"]'),
        ('F45', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F57', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F58', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F62', 'ANDAMIRO',     '["H","C","FS"]'),
        ('F63', 'ANDAMIRO',     '["H","C","FS"]'),
        -- Use ANDAMIRO as the fallback where no source credits the chart.
        ('507', 'ANDAMIRO',     '["N","H","C","FS","NM"]'),
        ('919', 'ANDAMIRO',     '["N","H","FS"]'),
        ('B01', 'ANDAMIRO',     '["N","H","FS"]')
)
INSERT OR ROLLBACK INTO chartStepmaker (chartId, stepmakerId, sortOrder, prefix)
SELECT c.chartId, s.stepmakerId, 0, ''
FROM credits x
CROSS JOIN json_each(x.slots) j
LEFT JOIN _nxa_chart_ids c ON c.code = x.code AND c.slot = j.value
LEFT JOIN stepmaker s ON s.internalTitle = x.stepmakerTitle;

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT c.chartId, e.versionId, o.operationId,
       CASE WHEN e.operationTitle = 'INSERT' THEN
           CASE WHEN e.code = 'E18' THEN 'USB unlock.'
                WHEN e.code = 'F41' AND e.slot = 'C' THEN 'Unlock condition: Reach 10% in Arcade Station.'
                 WHEN e.code = 'F41' AND e.slot IN ('H', 'FS')
                 THEN 'Unlock condition: Spend a total of 1,050 mileage on this remix in Special Zone.'
                 WHEN e.code = 'F57' AND e.slot = 'C'
                 THEN 'Unlock condition: Reach 30% in World Max.'
                 WHEN e.code = 'F57' AND e.slot IN ('H', 'FS')
                THEN 'Unlock condition: Clear [City of Parafora Psychi] mission in World Max.' END
       END
FROM _nxa_chart_ids c JOIN _nxa_chart_event e USING (code, slot)
LEFT JOIN operation o ON o.internalTitle = e.operationTitle
WHERE e.operationTitle IS NOT NULL;

-- No Despair and Solitary 1.5 no longer need USB in NXA.
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT e.chartId, v.versionId, o.operationId, NULL
FROM chartVersion e JOIN chart c USING (chartId)
JOIN songGameIdentifier g USING (songId)
JOIN _nxa_version nx2 ON nx2.key = 'NX2' AND nx2.versionId = e.versionId
JOIN _nxa_version v ON v.key = 'NXA'
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE g.gameIdentifier IN ('E01', 'E18') AND e.internalDescription = 'USB unlock.'
  AND NOT EXISTS (
      SELECT 1 FROM chartVersion n WHERE n.chartId = e.chartId AND n.versionId = v.versionId
  );

INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) FROM chartRating)
       + row_number() OVER (ORDER BY x.chartId, x.difficultyTitle), x.chartId, m.modeId, d.difficultyId
FROM (
    SELECT DISTINCT c.chartId, c.modeTitle, e.difficultyTitle
    FROM _nxa_chart_ids c JOIN _nxa_chart_event e USING (code, slot)
    WHERE e.difficultyTitle IS NOT NULL
) x
LEFT JOIN mode m ON m.internalTitle = x.modeTitle
LEFT JOIN difficulty d ON d.internalTitle = x.difficultyTitle;

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, c.chartId, e.versionId
FROM _nxa_chart_ids c JOIN _nxa_chart_event e USING (code, slot)
JOIN mode m ON m.internalTitle = c.modeTitle
JOIN difficulty d ON d.internalTitle = e.difficultyTitle
JOIN chartRating r ON r.chartId = c.chartId AND r.modeId = m.modeId AND r.difficultyId = d.difficultyId;

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) FROM chartLabel)
       + row_number() OVER (ORDER BY x.chartId, x.labelTitle), x.chartId, l.labelId
FROM (
    SELECT DISTINCT c.chartId, t.labelTitle
    FROM _nxa_chart_ids c JOIN _nxa_chart_tags t USING (code, slot)
) x
LEFT JOIN label l ON l.internalTitle = x.labelTitle;

INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT cl.chartLabelId, t.versionId, o.operationId, NULL
FROM _nxa_chart_ids c JOIN _nxa_chart_tags t USING (code, slot)
JOIN label l ON l.internalTitle = t.labelTitle
JOIN chartLabel cl ON cl.labelId = l.labelId AND cl.chartId = c.chartId
LEFT JOIN operation o ON o.internalTitle = t.operationTitle;

-- Reuse chart identities and ratings already recorded in other versions.
CREATE TEMP TABLE _nxa_chart_fix(
    code TEXT NOT NULL, labelTitle TEXT NOT NULL, chartId INTEGER NOT NULL UNIQUE,
    chartRatingId INTEGER NOT NULL, chartLabelId INTEGER NOT NULL,
    addEvents INTEGER NOT NULL, addLabel INTEGER NOT NULL, PRIMARY KEY (code, labelTitle)
);
WITH slots(code, labelTitle, modeTitle, difficultyTitle, addEvents, addLabel) AS (
    VALUES ('212', 'HARD',      'Single', '06', 0, 0),
           ('B13', 'NORMAL',    'Single', '03', 0, 1),
           ('B13', 'HARD',      'Single', '07', 0, 1),
           ('B13', 'CRAZY',     'Single', '16', 0, 1),
           ('B13', 'FREESTYLE', 'Double', '07', 0, 1),
           ('B13', 'NIGHTMARE', 'Double', '18', 0, 1),
           ('D03', 'NIGHTMARE', 'Double', '25', 0, 0),
           ('E24', 'HARD',      'Single', '16', 0, 0),
           ('F35', 'CRAZY',     'Single', '16', 1, 1),
           ('F35', 'FREESTYLE', 'Double', '06', 1, 1),
           ('F35', 'NIGHTMARE', 'Double', '16', 1, 1),
           ('F61', 'HARD',      'Single', '03', 1, 1),
           ('F61', 'CRAZY',     'Single', '13', 1, 1),
           ('F61', 'FREESTYLE', 'Double', '03', 1, 1)
), existing AS (
    SELECT g.gameIdentifier AS code, c.chartId, r.chartRatingId, cl.chartLabelId,
           l.internalTitle AS labelTitle, m.internalTitle AS modeTitle, d.internalTitle AS difficultyTitle
    FROM songGameIdentifier g JOIN chart c USING (songId)
    JOIN chartRating r USING (chartId) JOIN mode m USING (modeId) JOIN difficulty d USING (difficultyId)
    JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    WHERE g.gameIdentifier <> 'E24' OR EXISTS (
        SELECT 1 FROM chartLabel a JOIN label al USING (labelId)
        WHERE a.chartId = c.chartId AND al.internalTitle = 'ANOTHER'
    )
)
INSERT OR ROLLBACK INTO _nxa_chart_fix
SELECT s.code, s.labelTitle, e.chartId, e.chartRatingId, e.chartLabelId, s.addEvents, s.addLabel
FROM slots s LEFT JOIN existing e USING (code, labelTitle, modeTitle, difficultyTitle);

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId,
       CASE WHEN f.code = 'F35' AND f.labelTitle = 'CRAZY'
            THEN 'Unlock condition: Clear [*CH24 2] mission in Dream''s Kyma.' END
FROM _nxa_chart_fix f CROSS JOIN _nxa_version v
JOIN operation o ON o.internalTitle = 'INSERT'
WHERE f.addEvents AND v.key = 'NXA';

INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT f.chartId, v.versionId, o.operationId, NULL
FROM _nxa_chart_fix f JOIN _nxa_version v ON v.key = 'Fiesta'
JOIN operation o ON o.internalTitle = 'DELETE'
WHERE f.addEvents AND f.code IN ('F35', 'F61');

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT f.chartRatingId, f.chartId, v.versionId
FROM _nxa_chart_fix f CROSS JOIN _nxa_version v
WHERE v.key = 'NXA' AND f.code <> 'D03' AND NOT (f.code = 'B13' AND f.labelTitle = 'CRAZY');

-- Chimera shows the unnumbered DANGER rating in NXA, then D25 in Fiesta.
INSERT INTO chartRating (chartRatingId, chartId, modeId, difficultyId)
SELECT (SELECT max(chartRatingId) + 1 FROM chartRating), f.chartId, m.modeId, d.difficultyId
FROM _nxa_chart_fix f JOIN mode m ON m.internalTitle = 'Double'
JOIN difficulty d ON d.internalTitle = '??' WHERE f.code = 'D03';

INSERT INTO chartRatingVersion (chartRatingId, chartId, versionId)
SELECT r.chartRatingId, f.chartId, v.versionId
FROM _nxa_chart_fix f JOIN chartRating r USING (chartId) JOIN difficulty d USING (difficultyId)
JOIN mode m USING (modeId) CROSS JOIN _nxa_version v
WHERE f.code = 'D03' AND m.internalTitle = 'Double'
  AND ((v.key = 'NXA' AND d.internalTitle = '??') OR (v.key = 'Fiesta' AND r.chartRatingId = f.chartRatingId));

INSERT INTO chartLabel (chartLabelId, chartId, labelId)
SELECT (SELECT max(chartLabelId) + 1 FROM chartLabel), f.chartId, l.labelId
FROM _nxa_chart_fix f JOIN label l ON l.internalTitle = 'UNLOCK REQUIRED'
WHERE f.code = 'F35' AND f.labelTitle = 'CRAZY';

WITH labels AS (
    SELECT chartLabelId FROM _nxa_chart_fix WHERE addLabel
    UNION ALL
    SELECT cl.chartLabelId FROM _nxa_chart_fix f
    JOIN chartLabel cl USING (chartId) JOIN label l USING (labelId)
    WHERE f.code = 'F35' AND f.labelTitle = 'CRAZY' AND l.internalTitle = 'UNLOCK REQUIRED'
)
INSERT INTO chartLabelVersion (chartLabelId, versionId, operationId, internalDescription)
SELECT l.chartLabelId, v.versionId, o.operationId, NULL
FROM labels l CROSS JOIN _nxa_version v
JOIN operation o ON o.internalTitle = CASE v.key WHEN 'NXA' THEN 'INSERT' ELSE 'DELETE' END
WHERE v.key IN ('NXA', 'Fiesta');

-- Keep continuing charts free of NX2/NXA unlock text once the label ends.
WITH boundaries(previousKey, nextKey) AS (
    VALUES
        ('NX2', 'NXA'),
        ('NXA', 'Fiesta')
), expired AS (
    SELECT DISTINCT cl.chartId, dst.versionId, g.gameIdentifier AS code, old.internalDescription AS description
    FROM boundaries b
    JOIN _nxa_version src ON src.key = b.previousKey
    JOIN _nxa_version dst ON dst.key = b.nextKey
    JOIN chartLabelVersion lv ON lv.versionId = dst.versionId
    JOIN operation removed ON removed.operationId = lv.operationId AND removed.internalTitle = 'DELETE'
    JOIN chartLabel cl USING (chartLabelId)
    JOIN label l ON l.labelId = cl.labelId AND l.internalTitle = 'UNLOCK REQUIRED'
    JOIN chart c USING (chartId)
    JOIN songGameIdentifier g USING (songId)
    JOIN chartVersion old ON old.chartId = cl.chartId AND old.versionId = src.versionId
    JOIN operation active ON active.operationId = old.operationId AND active.internalTitle <> 'DELETE'
    WHERE (
        SELECT o.internalTitle
        FROM songVersion sv JOIN _nxa_chain p USING (versionId) JOIN operation o USING (operationId)
        WHERE sv.songId = c.songId AND p.position <= dst.position
        ORDER BY p.position DESC LIMIT 1
    ) <> 'DELETE'
      AND NOT EXISTS (
          SELECT 1 FROM chartVersion cv WHERE cv.chartId = cl.chartId AND cv.versionId = dst.versionId
      )
), notes AS (
    SELECT chartId, versionId, CASE
        WHEN code = 'F44' AND description LIKE 'Stepchart scroll at 1.15 rate so effective BPM is 138. Unlock condition:%'
            THEN 'Stepchart scroll at 1.15 rate so effective BPM is 138.'
        WHEN code = 'F53' AND description LIKE 'The chart scrolls at doubled BPM. Unlock condition:%'
            THEN 'The chart scrolls at doubled BPM.'
        WHEN code = 'F60' AND description = 'USB unlock. The chart scrolls at doubled BPM.'
            THEN 'The chart scrolls at doubled BPM.'
    END AS remainingDescription
    FROM expired
    WHERE description LIKE 'Unlock condition:%'
       OR description IN ('Time unlock.', 'Time unlock in NX2.', 'Unlock required.', 'USB unlock.')
       OR (code = 'F25' AND description = 'WorldMax 20% completion (doesn''t work if continued from NX2 file with higher %).')
       OR (code = 'F44' AND description LIKE 'Stepchart scroll at 1.15 rate so effective BPM is 138. Unlock condition:%')
       OR (code = 'F53' AND description LIKE 'The chart scrolls at doubled BPM. Unlock condition:%')
       OR (code = 'F60' AND description = 'USB unlock. The chart scrolls at doubled BPM.')
)
INSERT INTO chartVersion (chartId, versionId, operationId, internalDescription)
SELECT n.chartId, n.versionId, o.operationId, n.remainingDescription
FROM notes n JOIN operation o ON o.internalTitle = 'EXISTS';

DROP TABLE _nxa_chart_fix;
DROP VIEW _nxa_chart_tags;
DROP VIEW _nxa_chart_keys;
DROP VIEW _nxa_observed;
DROP VIEW _nxa_credits;
DROP TABLE _nxa_chart_ids;
DROP TABLE _nxa_song_ids;
DROP TABLE _nxa_title;
DROP TABLE _nxa_chart_event;
DROP TABLE _nxa_chart_state;
DROP TABLE _nxa_slot;
DROP TABLE _nxa_snapshot;
DROP TABLE _nxa_history;
DROP TABLE _nxa_track;
DROP TABLE _nxa_version;
DROP TABLE _nxa_chain;
DROP TABLE _nxa_release;

COMMIT;
