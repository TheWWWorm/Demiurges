# Full spell audit coverage

**684 of 684 registry records have completed source-review entries.** 0 have unresolved review work and 0 have no entry yet.

The scope includes both editions, creature cards and abilities, artifacts, and internal/support rows. EL2 comparisons must account for the final 1.03 executable. The original 1.01 replay corpus alone does not establish 1.03 parity.

`checked` records a source comparison with no issue found in the documented checks. It does not prove that every possible interaction is correct. `issue` links a confirmed discrepancy; `intentional_difference` records a documented departure. `unresolved` and `pending` remain unfinished.

Generated with `python -B audit/check_coverage.py`. Use `--require-complete` to fail on unfinished card, shared-system or native-model entries. The checker validates records, not the substance of the research. Shared-system and native-model ledgers are tracked separately and are also required before the audit is complete.

| Assignment | Total | Checked | Issue | Intentional difference | Unresolved | Pending |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [black](coverage/black.json) | 154 | 88 | 59 | 7 | 0 | 0 |
| [blue](coverage/blue.json) | 145 | 111 | 33 | 1 | 0 | 0 |
| [green](coverage/green.json) | 146 | 91 | 53 | 2 | 0 | 0 |
| [red](coverage/red.json) | 132 | 96 | 36 | 0 | 0 | 0 |
| [white-artifacts](coverage/white-artifacts.json) | 107 | 78 | 29 | 0 | 0 | 0 |

## Shared systems and simulation

- [shared-systems](coverage/shared-systems.json): review the recorded checks and outstanding work.
- [native-model](coverage/native-model.json): review the recorded checks and outstanding work.

| Review group | Total | Checked | Issue | Intentional difference | Unresolved | Pending |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| shared-systems | 18 | 2 | 16 | 0 | 0 | 0 |
| native-systems | 9 | 1 | 8 | 0 | 0 | 0 |
| native-families | 285 | 187 | 98 | 0 | 0 | 0 |
| native-cards | 684 | 525 | 159 | 0 | 0 | 0 |

[All 78 confirmed findings](FINDINGS.md). Card counts above are affected records, not unique defects.

## black

| Edition | Code | Class | Status | Findings |
| --- | --- | --- | --- | --- |
| el1 | ALST | Sorcery | checked |  |
| el1 | BDEX | Sorcery | checked |  |
| el1 | BGVL | Creature | checked |  |
| el1 | BRAB | Creature | checked |  |
| el1 | BRMC | Creature | issue | BLACK-DOOM-ORDER |
| el1 | BRMZ | Creature | checked |  |
| el1 | BRRL | Sorcery | issue | BLACK-BRRL-RMBD |
| el1 | BSMG | Creature | intentional_difference |  |
| el1 | CLFR | Enchantment | issue | NM-001 |
| el1 | CLON | Sorcery | issue | DUEL-002 |
| el1 | CTMN | Creature | checked |  |
| el1 | DELS | Enchantment | issue | NM-008 |
| el1 | DISM | Enchantment | issue | NM-008 |
| el1 | DPGS | Enchantment | checked |  |
| el1 | DRGS | Enchantment | checked |  |
| el1 | DWND | Enchantment | checked |  |
| el1 | ENAL | Sorcery | checked |  |
| el1 | ENFL | Sorcery | issue | BLACK-ENFL-RETREAT |
| el1 | ENRG | Enchantment | checked |  |
| el1 | EXIL | Sorcery | checked |  |
| el1 | FAIL | Enchantment | issue | NM-008, BLACK-FOREST-WITHDRAW |
| el1 | FMFI | Creature | issue | DUEL-013 |
| el1 | FRGS | Enchantment | checked |  |
| el1 | HOPR | Creature | checked |  |
| el1 | IMMB | Enchantment | issue | NM-001 |
| el1 | INCR | Sorcery | checked |  |
| el1 | IRAB | Creature | checked |  |
| el1 | IRMC | Creature | issue | BLACK-DOOM-ORDER |
| el1 | IRMZ | Creature | checked |  |
| el1 | IRRT | Enchantment | checked |  |
| el1 | JRRG | Sorcery | issue | BLACK-JRRG-GRAVE-ORDER |
| el1 | LQRL | Sorcery | checked |  |
| el1 | LSPC | Sorcery | checked |  |
| el1 | MCWO | Creature | checked |  |
| el1 | MCWU | Creature | checked |  |
| el1 | MCWY | Creature | checked |  |
| el1 | MDNS | Enchantment | checked |  |
| el1 | MDWP | Sorcery | checked |  |
| el1 | MLFI | Creature | issue | DUEL-013 |
| el1 | MNHP | Creature | checked |  |
| el1 | MXHP | Creature | checked |  |
| el1 | NOIS | Sorcery | checked |  |
| el1 | OVRL | Enchantment | checked |  |
| el1 | PALN | Enchantment | issue | DUEL-012 |
| el1 | PHWL | Creature | checked |  |
| el1 | PRFY | Sorcery | checked |  |
| el1 | PTRS | Creature | checked |  |
| el1 | PWTP | Sorcery | checked |  |
| el1 | QKFX | Sorcery | issue | DUEL-001 |
| el1 | RBRT | Enchantment | checked |  |
| el1 | RECL | Sorcery | checked |  |
| el1 | REDR | Enchantment | issue | DUEL-002, DUEL-011, DUEL-014 |
| el1 | REPR | Sorcery | checked |  |
| el1 | RFPT | Creature | checked |  |
| el1 | RPST | Enchantment | checked |  |
| el1 | RSET | Sorcery | intentional_difference |  |
| el1 | RZMN | Creature | checked |  |
| el1 | SCBR | Enchantment | checked |  |
| el1 | SFGS | Enchantment | issue | DUEL-004 |
| el1 | SLRP | Enchantment | issue | DUEL-007 |
| el1 | SMGS | Enchantment | intentional_difference |  |
| el1 | SMVL | Creature | checked |  |
| el1 | STAB | Creature | checked |  |
| el1 | STMC | Creature | issue | BLACK-DOOM-ORDER |
| el1 | STMZ | Creature | checked |  |
| el1 | STTX | Enchantment | issue | NM-009 |
| el1 | SWMN | Creature | checked |  |
| el1 | TPLF | Sorcery | issue | NM-007 |
| el1 | TRLB | Enchantment | issue | NM-004 |
| el1 | TWEN | Enchantment | checked |  |
| el1 | WETX | Enchantment | issue | NM-009 |
| el1 | WKHR | Creature | issue | LIFECYCLE-WKHR-ORDER, LIFECYCLE-WKHR-UNSUMMON, DUEL-014 |
| el1 | WLBL | Creature | checked |  |
| el1 | WLDG | Creature | checked |  |
| el1 | WLDT | Creature | checked |  |
| el1 | WLIL | Creature | checked |  |
| el2 | ALST | Sorcery | checked |  |
| el2 | BDEX | Sorcery | checked |  |
| el2 | BGVL | Creature | issue | DUEL-010, BLACK-FATALISM-ENBR |
| el2 | BRAB | Creature | checked |  |
| el2 | BRMC | Creature | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | BRMZ | Creature | issue | BLACK-PARASITE-ORDER, DUEL-019 |
| el2 | BRRL | Sorcery | issue | BLACK-BRRL-RMBD |
| el2 | BSMG | Creature | intentional_difference |  |
| el2 | CLFR | Enchantment | issue | NM-001 |
| el2 | CLON | Sorcery | issue | DUEL-002 |
| el2 | CTMN | Creature | issue | DUEL-010, WHITE-CUTTER-RETURN |
| el2 | DELS | Enchantment | issue | NM-008 |
| el2 | DISM | Enchantment | issue | NM-008 |
| el2 | DPGS | Enchantment | checked |  |
| el2 | DRGS | Enchantment | checked |  |
| el2 | DWND | Enchantment | checked |  |
| el2 | ENAL | Sorcery | checked |  |
| el2 | ENFL | Enchantment | issue | NM-001 |
| el2 | ENRG | Enchantment | checked |  |
| el2 | EWLD | Enchantment | intentional_difference |  |
| el2 | EXIL | Sorcery | checked |  |
| el2 | FAIL | Enchantment | issue | NM-008, BLACK-FOREST-WITHDRAW |
| el2 | FMFI | Creature | issue | DUEL-013 |
| el2 | FRGS | Enchantment | checked |  |
| el2 | HOPR | Creature | checked |  |
| el2 | IMMB | Enchantment | issue | NM-001 |
| el2 | INCR | Sorcery | checked |  |
| el2 | IRAB | Creature | checked |  |
| el2 | IRMC | Creature | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | IRMZ | Creature | issue | BLACK-PARASITE-ORDER, DUEL-019 |
| el2 | IRRT | Enchantment | checked |  |
| el2 | JRRG | Sorcery | checked |  |
| el2 | LQRL | Sorcery | checked |  |
| el2 | LSPC | Sorcery | checked |  |
| el2 | MCWO | Creature | checked |  |
| el2 | MCWU | Creature | checked |  |
| el2 | MCWY | Creature | checked |  |
| el2 | MDNS | Enchantment | checked |  |
| el2 | MDWP | Sorcery | issue | BLACK-MDWP-BMWM-ORDER |
| el2 | MLFI | Creature | issue | DUEL-013 |
| el2 | MNHP | Creature | checked |  |
| el2 | MXHP | Creature | checked |  |
| el2 | NOIS | Sorcery | checked |  |
| el2 | OVRL | Enchantment | checked |  |
| el2 | PALN | Enchantment | issue | DUEL-012, DUEL-019 |
| el2 | PHWL | Creature | checked |  |
| el2 | PRFY | Sorcery | issue | BLUE-009 |
| el2 | PTRS | Creature | issue | DUEL-010 |
| el2 | PWTP | Sorcery | checked |  |
| el2 | QKFX | Enchantment | issue | DUEL-001, DUEL-008 |
| el2 | RBRT | Enchantment | checked |  |
| el2 | RECL | Sorcery | checked |  |
| el2 | REDR | Enchantment | issue | DUEL-002, DUEL-011, DUEL-014 |
| el2 | REPR | Sorcery | checked |  |
| el2 | RFPT | Creature | issue | DUEL-010 |
| el2 | RPST | Enchantment | checked |  |
| el2 | RSET | Sorcery | intentional_difference |  |
| el2 | RZMN | Creature | issue | DUEL-010, WHITE-CUTTER-RETURN |
| el2 | SCBR | Enchantment | checked |  |
| el2 | SFGS | Enchantment | issue | DUEL-004 |
| el2 | SLRP | Enchantment | issue | DUEL-007 |
| el2 | SMGS | Enchantment | intentional_difference |  |
| el2 | SMVL | Creature | issue | DUEL-010, BLACK-FATALISM-ENBR |
| el2 | STAB | Creature | checked |  |
| el2 | STMC | Creature | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | STMZ | Creature | issue | BLACK-PARASITE-ORDER, DUEL-019 |
| el2 | STTX | Enchantment | issue | NM-009 |
| el2 | SWMN | Creature | issue | DUEL-010, WHITE-CUTTER-RETURN |
| el2 | TPLF | Sorcery | issue | NM-007, BLACK-TPLF-ENBR |
| el2 | TRLB | Enchantment | checked |  |
| el2 | TWEN | Enchantment | checked |  |
| el2 | WETX | Enchantment | issue | NM-009 |
| el2 | WKHR | Creature | issue | LIFECYCLE-WKHR-ORDER, LIFECYCLE-WKHR-UNSUMMON, DUEL-014 |
| el2 | WLBL | Creature | checked |  |
| el2 | WLDG | Creature | checked |  |
| el2 | WLDT | Creature | checked |  |
| el2 | WLIL | Creature | checked |  |
| el2 | WTX2 | Enchantment | issue | NM-009 |

## blue

| Edition | Code | Class | Status | Findings |
| --- | --- | --- | --- | --- |
| el1 | AILK | Enchantment | issue | BLUE-008 |
| el1 | AMNS | Sorcery | checked |  |
| el1 | AREL | Creature | checked |  |
| el1 | AVAS | Creature | checked |  |
| el1 | AVEL | Creature | checked |  |
| el1 | AVMK | Creature | checked |  |
| el1 | AVSC | Creature | checked |  |
| el1 | AWAK | Sorcery | checked |  |
| el1 | BANN | Sorcery | checked |  |
| el1 | BLDG | Creature | checked |  |
| el1 | BLNC | Sorcery | checked |  |
| el1 | BUDG | Creature | checked |  |
| el1 | CHCM | Enchantment | issue | BLUE-004, BLUE-008 |
| el1 | CLNP | Sorcery | checked |  |
| el1 | CLSP | Creature | checked |  |
| el1 | CNAR | Enchantment | checked |  |
| el1 | COPL | Enchantment | checked |  |
| el1 | CRHG | Sorcery | checked |  |
| el1 | CURS | Sorcery | issue | BLUE-001 |
| el1 | DECN | Sorcery | issue | BLUE-007 |
| el1 | ENFR | Sorcery | checked |  |
| el1 | ERBN | Enchantment | issue | BLUE-008 |
| el1 | EREL | Creature | checked |  |
| el1 | FDBK | Sorcery | checked |  |
| el1 | FLOD | Enchantment | checked |  |
| el1 | FOGG | Sorcery | issue | DUEL-015 |
| el1 | FREL | Creature | checked |  |
| el1 | FRWN | Sorcery | checked |  |
| el1 | FURY | Sorcery | checked |  |
| el1 | GBBR | Creature | checked |  |
| el1 | GBGN | Creature | checked |  |
| el1 | GBIN | Creature | checked |  |
| el1 | GIFT | Sorcery | intentional_difference |  |
| el1 | GRDG | Creature | checked |  |
| el1 | GRUN | Sorcery | issue | DUEL-001, LIFECYCLE-WKHR-UNSUMMON |
| el1 | HOAM | Enchantment | checked |  |
| el1 | HUNG | Sorcery | issue | BLUE-003 |
| el1 | ICST | Sorcery | checked |  |
| el1 | JUST | Sorcery | checked |  |
| el1 | LMMN | Creature | checked |  |
| el1 | LMWA | Creature | checked |  |
| el1 | LMWD | Creature | checked |  |
| el1 | LMWK | Creature | checked |  |
| el1 | LSDS | Enchantment | checked |  |
| el1 | LSUS | Sorcery | issue | BLUE-002, DUEL-001 |
| el1 | MALS | Sorcery | checked |  |
| el1 | MDBL | Sorcery | checked |  |
| el1 | MGHT | Enchantment | issue | BLUE-008 |
| el1 | PSBR | Enchantment | issue | BLUE-008 |
| el1 | RDDG | Creature | checked |  |
| el1 | RVHG | Sorcery | checked |  |
| el1 | RVHL | Creature | checked |  |
| el1 | SCSK | Enchantment | issue | BLUE-008 |
| el1 | SEHL | Creature | checked |  |
| el1 | SGHT | Enchantment | issue | BLUE-008 |
| el1 | SHFR | Enchantment | issue | BLUE-008 |
| el1 | SHSK | Enchantment | issue | BLUE-008 |
| el1 | SHSP | Creature | checked |  |
| el1 | SPTR | Enchantment | checked |  |
| el1 | SPWR | Enchantment | issue | BLUE-008 |
| el1 | STAT | Enchantment | issue | BLUE-008 |
| el1 | STSI | Enchantment | issue | DUEL-016 |
| el1 | SWHL | Creature | checked |  |
| el1 | TGSK | Enchantment | issue | BLUE-008 |
| el1 | UNSM | Sorcery | issue | DUEL-001, LIFECYCLE-WKHR-UNSUMMON |
| el1 | WLAR | Creature | checked |  |
| el1 | WLBZ | Creature | checked |  |
| el1 | WLFC | Creature | checked |  |
| el1 | WLWD | Creature | checked |  |
| el1 | WRSP | Creature | checked |  |
| el1 | WTEL | Creature | checked |  |
| el1 | WTLK | Enchantment | issue | BLUE-006, LIFECYCLE-WKHR-ORDER, LIFECYCLE-AURA-REVIVAL, BLUE-008 |
| el1 | WZSP | Creature | checked |  |
| el2 | AILK | Enchantment | checked |  |
| el2 | AMNS | Sorcery | checked |  |
| el2 | AREL | Creature | checked |  |
| el2 | AVAS | Creature | checked |  |
| el2 | AVEL | Creature | checked |  |
| el2 | AVMK | Creature | checked |  |
| el2 | AVSC | Creature | checked |  |
| el2 | AWAK | Sorcery | checked |  |
| el2 | BANN | Sorcery | checked |  |
| el2 | BLDG | Creature | checked |  |
| el2 | BLNC | Sorcery | checked |  |
| el2 | BUDG | Creature | checked |  |
| el2 | CHCM | Enchantment | issue | BLUE-004, WHITE-CUTTER-RETURN |
| el2 | CLNP | Sorcery | issue | BLUE-009 |
| el2 | CLSP | Creature | checked |  |
| el2 | CNAR | Enchantment | checked |  |
| el2 | COPL | Enchantment | checked |  |
| el2 | CRHG | Sorcery | checked |  |
| el2 | CURS | Sorcery | issue | BLUE-001 |
| el2 | DECN | Sorcery | issue | BLUE-007 |
| el2 | ENFR | Sorcery | checked |  |
| el2 | ERBN | Enchantment | checked |  |
| el2 | EREL | Creature | checked |  |
| el2 | FDBK | Sorcery | checked |  |
| el2 | FLOD | Enchantment | checked |  |
| el2 | FOGG | Sorcery | issue | DUEL-015 |
| el2 | FREL | Creature | checked |  |
| el2 | FRWN | Sorcery | checked |  |
| el2 | FURY | Sorcery | checked |  |
| el2 | GBBR | Creature | checked |  |
| el2 | GBGN | Creature | checked |  |
| el2 | GBIN | Creature | checked |  |
| el2 | GRDG | Creature | checked |  |
| el2 | GRUN | Sorcery | issue | DUEL-001, LIFECYCLE-WKHR-UNSUMMON |
| el2 | HOAM | Enchantment | checked |  |
| el2 | HUNG | Sorcery | issue | BLUE-003 |
| el2 | ICST | Sorcery | checked |  |
| el2 | JUST | Sorcery | checked |  |
| el2 | LMMN | Creature | checked |  |
| el2 | LMWA | Creature | checked |  |
| el2 | LMWD | Creature | checked |  |
| el2 | LMWK | Creature | checked |  |
| el2 | LSDS | Enchantment | checked |  |
| el2 | LSUS | Sorcery | issue | BLUE-002, DUEL-001 |
| el2 | MALS | Sorcery | checked |  |
| el2 | MDBL | Sorcery | checked |  |
| el2 | MGHT | Enchantment | checked |  |
| el2 | PSBR | Enchantment | checked |  |
| el2 | RDDG | Creature | checked |  |
| el2 | RVHG | Sorcery | checked |  |
| el2 | RVHL | Creature | checked |  |
| el2 | SCSK | Enchantment | checked |  |
| el2 | SEHL | Creature | checked |  |
| el2 | SGHT | Enchantment | checked |  |
| el2 | SHFR | Enchantment | checked |  |
| el2 | SHSK | Enchantment | checked |  |
| el2 | SHSP | Creature | issue | BLUE-005 |
| el2 | SPTR | Enchantment | checked |  |
| el2 | SPWR | Enchantment | checked |  |
| el2 | STAT | Enchantment | checked |  |
| el2 | STSI | Enchantment | issue | DUEL-016 |
| el2 | SWHL | Creature | checked |  |
| el2 | TGSK | Enchantment | checked |  |
| el2 | UNSM | Sorcery | issue | DUEL-001, LIFECYCLE-WKHR-UNSUMMON |
| el2 | WLAR | Creature | checked |  |
| el2 | WLBZ | Creature | checked |  |
| el2 | WLFC | Creature | checked |  |
| el2 | WLWD | Creature | checked |  |
| el2 | WRSP | Creature | checked |  |
| el2 | WTEL | Creature | checked |  |
| el2 | WTLK | Enchantment | issue | BLUE-006, LIFECYCLE-WKHR-ORDER, LIFECYCLE-AURA-REVIVAL |
| el2 | WZSP | Creature | checked |  |

## green

| Edition | Code | Class | Status | Findings |
| --- | --- | --- | --- | --- |
| el1 | ANFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el1 | ANTN | Creature | issue | DUEL-013 |
| el1 | ASLT | Sorcery | checked |  |
| el1 | BEHD | Creature | checked |  |
| el1 | BEQN | Creature | issue | LIFECYCLE-AURA-REVIVAL |
| el1 | BEWK | Creature | checked |  |
| el1 | BEWR | Creature | checked |  |
| el1 | BHMO | Creature | checked |  |
| el1 | BHWR | Creature | checked |  |
| el1 | BLSS | Sorcery | checked |  |
| el1 | CAFG | Creature | issue | GREEN-CAFG-SELF, GREEN-FTDS-ROLL |
| el1 | CANV | Sorcery | issue | DUEL-002 |
| el1 | CHNL | Sorcery | checked |  |
| el1 | CLSN | Sorcery | issue | BLUE-007 |
| el1 | CMBN | Enchantment | issue | DUEL-009 |
| el1 | CRIV | Sorcery | checked |  |
| el1 | DNFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el1 | DOMN | Enchantment | checked |  |
| el1 | DRFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el1 | ENLH | Enchantment | checked |  |
| el1 | ENVM | Enchantment | checked |  |
| el1 | ENWO | Enchantment | checked |  |
| el1 | ETTD | Sorcery | issue | DUEL-006 |
| el1 | FRNT | Sorcery | checked |  |
| el1 | FTDS | Enchantment | issue | GREEN-FTDS-CONTROL, GREEN-FTDS-ROLL |
| el1 | GIFG | Creature | issue | GREEN-FTDS-ROLL |
| el1 | GLDT | Sorcery | checked |  |
| el1 | GRFG | Creature | issue | GREEN-FTDS-ROLL |
| el1 | GRHE | Sorcery | checked |  |
| el1 | GRSN | Creature | checked |  |
| el1 | GRTN | Creature | issue | DUEL-013 |
| el1 | HAST | Enchantment | issue | NM-002 |
| el1 | HEAL | Sorcery | issue | GREEN-HEAL-ORDER |
| el1 | HRCN | Sorcery | checked |  |
| el1 | LASN | Creature | checked |  |
| el1 | LSHE | Enchantment | checked |  |
| el1 | MAHO | Creature | issue | BLACK-DOOM-ORDER |
| el1 | MNDP | Sorcery | checked |  |
| el1 | MNDW | Sorcery | checked |  |
| el1 | MNFL | Sorcery | intentional_difference |  |
| el1 | MNTH | Enchantment | checked |  |
| el1 | MNTP | Sorcery | checked |  |
| el1 | MNTS | Creature | checked |  |
| el1 | MNTX | Enchantment | checked |  |
| el1 | MOBE | Creature | issue | GREEN-MOBE-AURA |
| el1 | MOTI | Creature | checked |  |
| el1 | MTPT | Creature | checked |  |
| el1 | MTSC | Creature | checked |  |
| el1 | MYHO | Creature | issue | BLACK-DOOM-ORDER |
| el1 | SACR | Enchantment | checked |  |
| el1 | SHCL | Enchantment | checked |  |
| el1 | SNCR | Sorcery | checked |  |
| el1 | SNHG | Sorcery | checked |  |
| el1 | SNRG | Sorcery | checked |  |
| el1 | SPBA | Enchantment | issue | BLACK-DOOM-ORDER |
| el1 | SPFG | Creature | issue | GREEN-FTDS-ROLL |
| el1 | SPLK | Enchantment | issue | GREEN-SPLK-ORDER |
| el1 | SPWB | Enchantment | issue | DUEL-004 |
| el1 | STWO | Enchantment | checked |  |
| el1 | SWSN | Creature | checked |  |
| el1 | SYMB | Sorcery | checked |  |
| el1 | TANT | Creature | issue | DUEL-013 |
| el1 | THIF | Enchantment | checked |  |
| el1 | TIQN | Creature | issue | LIFECYCLE-AURA-REVIVAL |
| el1 | TIWK | Creature | checked |  |
| el1 | TIWR | Creature | checked |  |
| el1 | TNSA | Creature | issue | DUEL-013 |
| el1 | TRAD | Sorcery | issue | NM-005 |
| el1 | TRSN | Creature | checked |  |
| el1 | TWST | Sorcery | checked |  |
| el1 | UPGD | Enchantment | checked |  |
| el1 | VTLY | Enchantment | checked |  |
| el2 | ANFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el2 | ANTN | Creature | issue | DUEL-013 |
| el2 | ASLT | Sorcery | checked |  |
| el2 | BEHD | Creature | checked |  |
| el2 | BEQN | Creature | issue | LIFECYCLE-AURA-REVIVAL |
| el2 | BEWK | Creature | checked |  |
| el2 | BEWR | Creature | checked |  |
| el2 | BHMO | Creature | checked |  |
| el2 | BHWR | Creature | checked |  |
| el2 | BLSS | Sorcery | checked |  |
| el2 | CAFG | Creature | issue | GREEN-CAFG-SELF, GREEN-FTDS-ROLL |
| el2 | CANV | Sorcery | issue | DUEL-002 |
| el2 | CHNL | Sorcery | checked |  |
| el2 | CLSN | Sorcery | issue | BLUE-007 |
| el2 | CMBN | Enchantment | checked |  |
| el2 | CRIV | Sorcery | checked |  |
| el2 | DNFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el2 | DOMN | Enchantment | checked |  |
| el2 | DRFR | Enchantment | issue | NM-003, BLACK-FOREST-WITHDRAW |
| el2 | ENLH | Sorcery | checked |  |
| el2 | ENVM | Enchantment | checked |  |
| el2 | ENWO | Enchantment | checked |  |
| el2 | ESWS | Enchantment | checked |  |
| el2 | ETRS | Enchantment | checked |  |
| el2 | ETTD | Sorcery | checked |  |
| el2 | FRNT | Sorcery | issue | GREEN-PLANE-GUARD, NM-010 |
| el2 | FTDS | Enchantment | issue | GREEN-FTDS-ROLL |
| el2 | GIFG | Creature | issue | GREEN-FTDS-ROLL |
| el2 | GLDT | Sorcery | checked |  |
| el2 | GRFG | Creature | issue | GREEN-FTDS-ROLL |
| el2 | GRHE | Sorcery | checked |  |
| el2 | GRSN | Creature | checked |  |
| el2 | GRTN | Creature | issue | DUEL-013 |
| el2 | HAST | Enchantment | issue | NM-002 |
| el2 | HEAL | Sorcery | checked |  |
| el2 | HRCN | Sorcery | checked |  |
| el2 | LASN | Creature | checked |  |
| el2 | LSHE | Enchantment | checked |  |
| el2 | MAHO | Creature | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | MNDP | Sorcery | checked |  |
| el2 | MNDW | Sorcery | checked |  |
| el2 | MNFL | Sorcery | intentional_difference |  |
| el2 | MNTH | Enchantment | checked |  |
| el2 | MNTP | Sorcery | checked |  |
| el2 | MNTS | Creature | checked |  |
| el2 | MNTX | Enchantment | checked |  |
| el2 | MOBE | Creature | issue | GREEN-MOBE-AURA |
| el2 | MOTI | Creature | checked |  |
| el2 | MTPT | Creature | checked |  |
| el2 | MTSC | Creature | checked |  |
| el2 | MYHO | Creature | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | SACR | Enchantment | checked |  |
| el2 | SHCL | Enchantment | checked |  |
| el2 | SNCR | Sorcery | checked |  |
| el2 | SNHG | Sorcery | checked |  |
| el2 | SNRG | Sorcery | checked |  |
| el2 | SPBA | Enchantment | issue | DUEL-010, BLACK-DOOM-ORDER |
| el2 | SPFG | Creature | issue | GREEN-FTDS-ROLL |
| el2 | SPLK | Enchantment | issue | GREEN-SPLK-ORDER |
| el2 | SPWB | Enchantment | issue | DUEL-004 |
| el2 | STWO | Enchantment | checked |  |
| el2 | SWSN | Creature | checked |  |
| el2 | SYMB | Sorcery | checked |  |
| el2 | TANT | Creature | issue | DUEL-013 |
| el2 | THIF | Enchantment | checked |  |
| el2 | TIQN | Creature | issue | LIFECYCLE-AURA-REVIVAL |
| el2 | TIWK | Creature | checked |  |
| el2 | TIWR | Creature | checked |  |
| el2 | TNSA | Creature | issue | DUEL-013 |
| el2 | TRAD | Sorcery | issue | NM-005 |
| el2 | TRSN | Creature | checked |  |
| el2 | TWST | Sorcery | issue | GREEN-TWST-SURVIVOR |
| el2 | UPGD | Enchantment | checked |  |
| el2 | VTLY | Enchantment | checked |  |

## red

| Edition | Code | Class | Status | Findings |
| --- | --- | --- | --- | --- |
| el1 | ANHL | Sorcery | checked |  |
| el1 | ASST | Sorcery | checked |  |
| el1 | BASO | Enchantment | checked |  |
| el1 | BATT | Creature | issue | DUEL-013 |
| el1 | BLKD | Enchantment | checked |  |
| el1 | BRGR | Sorcery | checked |  |
| el1 | BROT | Enchantment | checked |  |
| el1 | CCLP | Creature | checked |  |
| el1 | CLIG | Sorcery | checked |  |
| el1 | CNBL | Sorcery | issue | DUEL-002 |
| el1 | COMT | Sorcery | checked |  |
| el1 | CRBL | Enchantment | checked |  |
| el1 | CTST | Sorcery | checked |  |
| el1 | DMRT | Creature | issue | GREEN-FTDS-ROLL |
| el1 | DRAT | Creature | issue | GREEN-FTDS-ROLL |
| el1 | DSIG | Sorcery | issue | RED-DSIG-PAYMENT |
| el1 | ERQA | Sorcery | checked |  |
| el1 | ETCH | Sorcery | issue | DUEL-003, DUEL-011 |
| el1 | FLIC | Sorcery | checked |  |
| el1 | FRBL | Enchantment | checked |  |
| el1 | FRST | Sorcery | checked |  |
| el1 | FRWA | Sorcery | checked |  |
| el1 | GBAT | Creature | issue | DUEL-013 |
| el1 | GEYS | Sorcery | checked |  |
| el1 | GROG | Creature | checked |  |
| el1 | IMML | Enchantment | checked |  |
| el1 | JYHD | Enchantment | checked |  |
| el1 | KBEL | Creature | checked |  |
| el1 | KBGD | Creature | issue | BLACK-GUARD-RETREAT-ORDER |
| el1 | KBSH | Creature | checked |  |
| el1 | KBWR | Creature | checked |  |
| el1 | LGST | Sorcery | checked |  |
| el1 | LSST | Enchantment | checked |  |
| el1 | MNBN | Enchantment | checked |  |
| el1 | MNBR | Sorcery | checked |  |
| el1 | MNST | Sorcery | checked |  |
| el1 | MNVR | Enchantment | checked |  |
| el1 | NWLF | Creature | checked |  |
| el1 | OGKN | Creature | checked |  |
| el1 | OREL | Creature | checked |  |
| el1 | ORGD | Creature | issue | BLACK-GUARD-RETREAT-ORDER |
| el1 | ORSH | Creature | checked |  |
| el1 | ORWR | Creature | checked |  |
| el1 | PLMR | Sorcery | issue | DUEL-002 |
| el1 | PRAT | Creature | issue | GREEN-FTDS-ROLL |
| el1 | RIFT | Sorcery | checked |  |
| el1 | RIOT | Enchantment | checked |  |
| el1 | RKWL | Creature | checked |  |
| el1 | RNST | Enchantment | checked |  |
| el1 | SHWL | Creature | checked |  |
| el1 | SLWL | Creature | checked |  |
| el1 | SMOK | Enchantment | checked |  |
| el1 | SNOV | Sorcery | checked |  |
| el1 | STRG | Enchantment | checked |  |
| el1 | STRT | Creature | issue | GREEN-FTDS-ROLL |
| el1 | TREM | Sorcery | checked |  |
| el1 | VBAT | Creature | issue | DUEL-013 |
| el1 | VOLC | Sorcery | checked |  |
| el1 | WEAK | Enchantment | checked |  |
| el1 | WHAS | Sorcery | checked |  |
| el1 | WLBR | Creature | checked |  |
| el1 | WLIF | Creature | issue | RED-WLIF-PAYMENT |
| el1 | WLLV | Creature | checked |  |
| el1 | WLMG | Creature | checked |  |
| el1 | WNFL | Sorcery | checked |  |
| el1 | ZAPP | Sorcery | checked |  |
| el2 | ANHL | Sorcery | issue | RED-ANHL-SNAPSHOT |
| el2 | ASST | Sorcery | checked |  |
| el2 | BASO | Enchantment | issue | RED-DEATH-ORDER |
| el2 | BATT | Creature | issue | RED-DEATH-ORDER, DUEL-013 |
| el2 | BLKD | Enchantment | checked |  |
| el2 | BRGR | Sorcery | issue | RED-BRGR-ORDER |
| el2 | BROT | Enchantment | checked |  |
| el2 | CCLP | Creature | checked |  |
| el2 | CLIG | Sorcery | issue | RED-DEATH-ORDER |
| el2 | CNBL | Sorcery | issue | DUEL-002 |
| el2 | COMT | Sorcery | checked |  |
| el2 | CRBL | Enchantment | checked |  |
| el2 | CTST | Sorcery | checked |  |
| el2 | DMRT | Creature | issue | GREEN-FTDS-ROLL |
| el2 | DRAT | Creature | issue | GREEN-FTDS-ROLL |
| el2 | DSIG | Sorcery | issue | RED-DSIG-PAYMENT |
| el2 | ERQA | Sorcery | checked |  |
| el2 | ETCH | Sorcery | issue | DUEL-003, DUEL-011 |
| el2 | FLIC | Sorcery | checked |  |
| el2 | FRBL | Enchantment | checked |  |
| el2 | FRST | Sorcery | checked |  |
| el2 | FRWA | Sorcery | checked |  |
| el2 | GBAT | Creature | issue | DUEL-013 |
| el2 | GEYS | Sorcery | checked |  |
| el2 | GROG | Creature | checked |  |
| el2 | IMML | Enchantment | checked |  |
| el2 | JYHD | Enchantment | checked |  |
| el2 | KBEL | Creature | issue | RED-KBEL-PLANE |
| el2 | KBGD | Creature | issue | BLACK-GUARD-RETREAT-ORDER |
| el2 | KBSH | Creature | checked |  |
| el2 | KBWR | Creature | checked |  |
| el2 | LGST | Sorcery | checked |  |
| el2 | LSST | Enchantment | checked |  |
| el2 | MNBN | Enchantment | checked |  |
| el2 | MNBR | Enchantment | checked |  |
| el2 | MNST | Enchantment | checked |  |
| el2 | MNVR | Sorcery | checked |  |
| el2 | NWLF | Creature | checked |  |
| el2 | OGKN | Creature | checked |  |
| el2 | OREL | Creature | checked |  |
| el2 | ORGD | Creature | issue | BLACK-GUARD-RETREAT-ORDER |
| el2 | ORSH | Creature | issue | RED-ORSH-STASIS |
| el2 | ORWR | Creature | checked |  |
| el2 | PLMR | Sorcery | issue | DUEL-002 |
| el2 | PRAT | Creature | issue | GREEN-FTDS-ROLL |
| el2 | RIFT | Sorcery | checked |  |
| el2 | RIOT | Enchantment | checked |  |
| el2 | RKWL | Creature | checked |  |
| el2 | RNST | Enchantment | checked |  |
| el2 | SHWL | Creature | checked |  |
| el2 | SLWL | Creature | checked |  |
| el2 | SMOK | Enchantment | checked |  |
| el2 | SNOV | Sorcery | checked |  |
| el2 | STRG | Enchantment | checked |  |
| el2 | STRT | Creature | issue | GREEN-FTDS-ROLL |
| el2 | TREM | Sorcery | checked |  |
| el2 | VBAT | Creature | issue | DUEL-013 |
| el2 | VOLC | Sorcery | checked |  |
| el2 | WEAK | Enchantment | issue | RED-DEATH-ORDER |
| el2 | WHAS | Sorcery | checked |  |
| el2 | WLBR | Creature | checked |  |
| el2 | WLIF | Creature | issue | RED-WLIF-PAYMENT |
| el2 | WLLV | Creature | checked |  |
| el2 | WLMG | Creature | checked |  |
| el2 | WNFL | Sorcery | checked |  |
| el2 | ZAPP | Sorcery | issue | DUEL-014 |

## white-artifacts

| Edition | Code | Class | Status | Findings |
| --- | --- | --- | --- | --- |
| el1 | BRRD | Sorcery | checked |  |
| el1 | DMRD | Enchantment | issue | WHITE-ARTIFACT-RETURNS |
| el1 | ETAM | Enchantment | issue | WHITE-ARTIFACT-RETURNS |
| el1 | LNRD | Sorcery | issue | WHITE-ARTIFACT-RETURNS |
| el1 | PCDU | Sorcery | checked |  |
| el1 | RDCL | Sorcery | checked |  |
| el1 | RDCM | Sorcery | issue | WHITE-ARTIFACT-RETURNS |
| el1 | RDDF | Sorcery | issue | WHITE-ARTIFACT-RETURNS |
| el1 | RDHL | Sorcery | checked |  |
| el1 | RDIS | Enchantment | issue | WHITE-ARTIFACT-RETURNS |
| el1 | RDKN | Creature | issue | WHITE-ARTIFACT-RETURNS |
| el1 | RDLG | Sorcery | checked |  |
| el1 | RDRS | Sorcery | checked |  |
| el1 | SPBR | Sorcery | checked |  |
| el1 | SPRG | Sorcery | checked |  |
| el1 | WNBL | Sorcery | issue | WHITE-ARTIFACT-RETURNS, DUEL-005, WHITE-WNBL-DISPEL |
| el1 | WNHR | Creature | checked |  |
| el1 | WNMG | Creature | checked |  |
| el1 | WNPZ | Enchantment | issue | WHITE-ARTIFACT-RETURNS |
| el1 | WRBN | Enchantment | issue | WHITE-ARTIFACT-RETURNS |
| el2 | ALLC | Enchantment | checked |  |
| el2 | ALNS | Enchantment | checked |  |
| el2 | AOLS | Sorcery | checked |  |
| el2 | AOUD | Sorcery | checked |  |
| el2 | AOUE | Sorcery | checked |  |
| el2 | AOUF | Sorcery | checked |  |
| el2 | AOUJ | Sorcery | checked |  |
| el2 | AOUP | Sorcery | checked |  |
| el2 | AOUS | Sorcery | issue | WHITE-CRUEL-ETHER |
| el2 | BLNK | Sorcery | checked |  |
| el2 | BNSH | Sorcery | checked |  |
| el2 | BRRD | Sorcery | checked |  |
| el2 | CNSP | Enchantment | checked |  |
| el2 | COUT | Sorcery | checked |  |
| el2 | DMRD | Enchantment | checked |  |
| el2 | DRCD | Sorcery | checked |  |
| el2 | EHUN | Creature | checked |  |
| el2 | EKON | Creature | checked |  |
| el2 | ELKS | Enchantment | checked |  |
| el2 | EMAG | Creature | checked |  |
| el2 | ENBR | Enchantment | issue | DUEL-012 |
| el2 | ETAM | Enchantment | checked |  |
| el2 | FTCH | Sorcery | checked |  |
| el2 | GBNS | Sorcery | checked |  |
| el2 | GCWR | Enchantment | issue | DUEL-016 |
| el2 | GEWR | Enchantment | issue | DUEL-016 |
| el2 | GIFT | Sorcery | checked |  |
| el2 | GRPL | Sorcery | checked |  |
| el2 | GSWR | Enchantment | issue | WHITE-OST3-WARD-COST, DUEL-016 |
| el2 | LCWR | Enchantment | issue | DUEL-016 |
| el2 | LEWR | Enchantment | issue | DUEL-016 |
| el2 | LFGR | Enchantment | issue | DUEL-008, DUEL-010, DUEL-012, GREEN-PLANE-GUARD |
| el2 | LNRD | Sorcery | checked |  |
| el2 | LSWR | Enchantment | issue | WHITE-OST3-WARD-COST, DUEL-016 |
| el2 | OBLS | Sorcery | checked |  |
| el2 | OCLV | Sorcery | checked |  |
| el2 | OCRP | Enchantment | checked |  |
| el2 | OEXC | Enchantment | checked |  |
| el2 | OFLX | Sorcery | checked |  |
| el2 | OMSW | Sorcery | checked |  |
| el2 | OMWP | Sorcery | checked |  |
| el2 | ORFT | Sorcery | checked |  |
| el2 | ORPL | Sorcery | checked |  |
| el2 | OSJ1 | Creature | checked |  |
| el2 | OSJ2 | Creature | checked |  |
| el2 | OSJ3 | Creature | issue | WHITE-OST3-WARD-COST |
| el2 | OST1 | Enchantment | checked |  |
| el2 | OST2 | Enchantment | checked |  |
| el2 | OST3 | Enchantment | issue | WHITE-OST3-WARD-COST |
| el2 | OSWP | Enchantment | checked |  |
| el2 | OUD1 | Creature | checked |  |
| el2 | OUD2 | Creature | checked |  |
| el2 | OUD3 | Creature | checked |  |
| el2 | OUE1 | Creature | checked |  |
| el2 | OUE2 | Creature | checked |  |
| el2 | OUE3 | Creature | checked |  |
| el2 | OUS1 | Creature | issue | WHITE-CRUEL-ETHER |
| el2 | OUS2 | Creature | issue | WHITE-CRUEL-ETHER |
| el2 | OUS3 | Creature | issue | WHITE-CRUEL-ETHER |
| el2 | PCDU | Sorcery | checked |  |
| el2 | PLSL | Sorcery | checked |  |
| el2 | PLWP | Enchantment | issue | WHITE-PALE-WARP-ORDER |
| el2 | POUT | Enchantment | checked |  |
| el2 | PRBN | Enchantment | checked |  |
| el2 | PRGD | Enchantment | issue | WHITE-BEACON-CONTROL |
| el2 | PRWR | Enchantment | issue | WHITE-ASPECT-WARD-THORNS, DUEL-017 |
| el2 | PRWT | Enchantment | checked |  |
| el2 | RDCL | Sorcery | checked |  |
| el2 | RDCM | Enchantment | issue | WHITE-CUTTER-RETURN |
| el2 | RDDF | Sorcery | checked |  |
| el2 | RDHL | Sorcery | checked |  |
| el2 | RDIS | Enchantment | checked |  |
| el2 | RDKN | Creature | checked |  |
| el2 | RDLG | Sorcery | checked |  |
| el2 | RDRS | Sorcery | checked |  |
| el2 | SMFX | Creature | checked |  |
| el2 | SMTG | Creature | checked |  |
| el2 | SMWB | Creature | checked |  |
| el2 | SPBL | Enchantment | checked |  |
| el2 | SPBR | Sorcery | checked |  |
| el2 | SPRG | Sorcery | checked |  |
| el2 | STSK | Enchantment | checked |  |
| el2 | WNBL | Sorcery | issue | DUEL-005, WHITE-WNBL-DISPEL |
| el2 | WNHR | Creature | checked |  |
| el2 | WNMG | Creature | checked |  |
| el2 | WNPZ | Enchantment | checked |  |
| el2 | WRBN | Enchantment | checked |  |
