-- Iteration 25: repair card history after 24, before or after Phoenix 2 v1.04.
-- Apply with sqlite3 -bail DATABASE < FILE.
-- Pump Out resolves a card by its last event on the version's own branch.
-- A song leaving the roster does not retire its artwork.
-- https://pumpout2020.anyhowstep.com/dist/main.js (songCardIdAtVersion)

BEGIN IMMEDIATE;

-- Require the corrected 3rd Hypnosis history from 24.
CREATE TEMP TABLE _card25_requires_24 (chartId INTEGER NOT NULL);
INSERT OR ROLLBACK INTO _card25_requires_24 VALUES ((
    SELECT e.chartId FROM chartVersion e JOIN operation o USING (operationId)
    WHERE e.chartId = 106 AND e.versionId = 97 AND o.internalTitle = 'DELETE'
));
DROP TABLE _card25_requires_24;

-- Radetzky Can Can: keep 913.png until the XX replacement. Preserve the
-- existing XX REVIVE of 913-revive.png and the separate PRO Encore event.
UPDATE OR ROLLBACK songCardVersion
SET versionId = 145
WHERE songCardId = (SELECT songCardId FROM songCard WHERE songId = 763 AND path = '/img/card/913.png')
  AND versionId = 82 AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
  AND EXISTS (
      SELECT 1 FROM songCard c JOIN songCardVersion e USING (songCardId) JOIN operation o USING (operationId)
      WHERE c.songId = 763 AND c.path = '/img/card/913-revive.png'
        AND e.versionId = 145 AND o.internalTitle = 'REVIVE'
  );

-- Undo the 37 remaining card removals copied from early song availability.
-- This also restores With My Lover in Zero and NX via the 3rd card.
DELETE FROM songCardVersion
WHERE internalDescription IS NULL
  AND (songCardId, versionId, operationId) IN (
      SELECT c.songCardId, s.versionId, s.operationId
      FROM songCard c JOIN songVersion s USING (songId) JOIN operation o USING (operationId)
      WHERE o.internalTitle = 'DELETE' AND (
          (c.songId = 706 AND s.versionId = 93)                            -- BanYa Hard Mix
          OR (c.songId IN (761, 762) AND s.versionId IN (89, 87))         -- 305, 304
          OR (c.songId = 763 AND s.versionId IN (91, 89))                 -- 913
          OR (c.songId BETWEEN 1335 AND 1342 AND s.versionId = 90)        -- Premiere Brazil
          OR (c.songId BETWEEN 1343 AND 1349 AND s.versionId = 91)        -- Extra
          OR (c.songId BETWEEN 1350 AND 1357 AND s.versionId IN (98, 97, 93))
          OR (c.songId = 1358 AND s.versionId = 95)                       -- Kiss
      )
  );

-- The six remixes kept their original artwork on returning in The Collection.
DELETE FROM songCardVersion
WHERE songCardId IN (SELECT songCardId FROM songCard WHERE songId BETWEEN 1350 AND 1355)
  AND versionId = 95 AND operationId = (SELECT operationId FROM operation WHERE internalTitle = 'REVIVE')
  AND internalDescription IS NULL;

-- Keep only the 3rd debut for 304/305 and the Extra debut for 913 in the
-- early arcade history. The later XX events belong to the original database.
DELETE FROM songCardVersion
WHERE operationId = (SELECT operationId FROM operation WHERE internalTitle = 'INSERT')
  AND internalDescription IS NULL AND (
      (songCardId IN (SELECT songCardId FROM songCard WHERE songId IN (761, 762))
          AND versionId IN (96, 95, 94, 91, 90, 88))
      OR (songCardId = (SELECT songCardId FROM songCard WHERE songId = 763 AND path = '/img/card/913.png')
          AND versionId IN (90, 87, 85, 84, 83))
  );

-- Fiesta v1.10: songVersion records the change of banners at v1.20.
-- Napalm: https://youtu.be/9bImIgeRBgA?t=25
-- Dieciseis: https://youtu.be/X2W-5sLsGrY?t=28
-- The two PNGs are perspective-corrected cabinet captures with glare reduced.
-- Menu comparison: https://youtu.be/2sDUJHIpamA?t=13
--
-- PRO 2 Gauntlet: the Full Song stages use the Arcade loading screens.
-- Course selection shows a separate banner: https://youtu.be/L7fhKF9AOuM?t=750
-- Sounds Like a Vospi: https://youtu.be/CTeSfigMrNE?t=10 and https://youtu.be/CTeSfigMrNE?t=165
-- Heavy Metal: https://youtu.be/axkBP_ECAbs?t=200
-- Exclusives: https://youtu.be/tAj_Qy4Qx0s?t=225 and https://youtu.be/ZsYQiR28UIc?t=230
-- The recordings identify the pictures. Stage debut dates follow 22.
-- Z already has the same artwork on its Full Song record.
--
-- Allocate below the original first card (4972) so applying 25 before 1.04
-- leaves the patch's MAX(songCardId) allocations unchanged.
CREATE TEMP TABLE _card25_period (
    songCardId INTEGER PRIMARY KEY, songId INTEGER NOT NULL, path TEXT NOT NULL,
    debut INTEGER NOT NULL, replacementVersion INTEGER NOT NULL, replacementCard INTEGER NOT NULL,
    operation TEXT NOT NULL, note TEXT
);
INSERT INTO _card25_period VALUES
    (4967, 165, '/img/card/Fiesta_1_10_Napalm.png',    164, 165, 5137, 'INSERT', NULL),
    (4968, 171, '/img/card/Fiesta_1_10_Dieciseis.png', 164, 165, 5143, 'INSERT', NULL),
    (4969, 598, '/img/card/PE343.png', 214, 204, 5563, 'EXISTS', 'Gauntlet loading screen: Sounds Like a Vospi, stage 2.'),
    (4970, 602, '/img/card/105.png',   214, 204, 5567, 'EXISTS', 'Gauntlet loading screen: Sounds Like a Vospi, stage 1.'),
    (4971, 603, '/img/card/141.png',   213, 204, 5568, 'EXISTS', 'Gauntlet loading screen: Heavy Metal, stage 3.');

INSERT OR ROLLBACK INTO songCard (songCardId, songId, path, sortOrder)
SELECT x.songCardId, x.songId, x.path, 1 FROM _card25_period x
WHERE NOT EXISTS (
    SELECT 1 FROM songCard c
    WHERE (c.songCardId, c.songId, c.path) = (x.songCardId, x.songId, x.path)
);

-- Close the earlier artwork exactly when its successor takes over. This
-- preserves the active card sets in Fiesta v1.20 and Infinity v1.03.
WITH events(songCardId, versionId, operation, note) AS (
    SELECT songCardId, debut, operation, note FROM _card25_period
    UNION ALL
    SELECT x.songCardId, x.replacementVersion, 'DELETE', NULL
    FROM _card25_period x JOIN songCard c USING (songId)
    JOIN songCardVersion e ON e.songCardId = c.songCardId
    JOIN operation o ON o.operationId = e.operationId
    WHERE (c.songCardId, e.versionId) = (x.replacementCard, x.replacementVersion)
      AND o.internalTitle = 'INSERT'
)
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT e.songCardId, e.versionId, o.operationId, e.note
FROM events e JOIN operation o ON o.internalTitle = e.operation
WHERE 1
ON CONFLICT (songCardId, versionId) DO NOTHING;
DROP TABLE _card25_period;

-- As in 21, EXISTS links a known display asset at an earlier appearance.
-- Match both song and path: Z Full and Z - The New Legend share PE392.png.
WITH links(songId, versionId, filename, note) AS (
    VALUES
        (547, 145, 'PE55.png',       NULL), -- Kitty Cat: XX is independent of PRO / Infinity.
        (406,  81, 'D26.png',        NULL), -- Haley: NX 1.05
        (102, 209, '267.png',        NULL), -- Chimera: PRO Initial
        ( 77, 204, '243.png',        NULL), -- What Do You Really Want?: Infinity v1.03
        (131, 204, '46.png',         NULL), -- U Got 2 Know: Infinity v1.03
        (764,  82, 'C07-revive.png', 'Reused Jump artwork for Zero.'),
        (767,  81, 'D36-revive.png', 'Reused BanYa-P Classic Remix artwork for NX.'),
        (766,  79, 'F32-revive.png', 'Reused Ugly duck Toccata artwork for NX Absolute.'),
        (606, 213, 'PE392.png', 'Gauntlet loading screen: Exclusives, stage 3.')
)
INSERT INTO songCardVersion (songCardId, versionId, operationId, internalDescription)
SELECT c.songCardId, x.versionId, o.operationId, x.note
FROM links x JOIN songCard c USING (songId) JOIN songVersion s USING (songId, versionId)
JOIN operation o ON o.internalTitle = 'EXISTS'
WHERE c.path = '/img/card/' || x.filename
  AND s.operationId <> (SELECT operationId FROM operation WHERE internalTitle = 'DELETE')
ON CONFLICT (songCardId, versionId) DO NOTHING;

COMMIT;
