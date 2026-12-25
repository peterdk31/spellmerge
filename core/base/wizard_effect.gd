class_name WizardEffect
extends MetaEffect
## A meta effect that makes every seat's wizard a little stronger (or, a pact's, weaker) (docs/milestones/meta-progression.md,
## "An unlock or an upgrade is one folder"; MP10, the tome; the owner, 2026-12-15: "Base stats can be
## increased at a tome", small boosts): `share_bp` basis points more of one of a wizard's base stats
## (`stat`, one of `WizardSection.STATS`: 500 is +5%) a rank built, written into the ruling's `wizard`
## section (`WizardSection`), shares of one stat added. Read by Player as it stands a seat's wizard.
## The tome's four entries (content/meta/vitality, might, focus, stride) are each one.
## **It may lower a stat too** (MP13, a pact's price: Brittle Staff's most health × 0.75 is -2500): a
## share below 0 is a share less, added with the rest as any other (the tome's +15% and a pact's -25%
## leave -10%), and the stat is multiplied by what they come to (`WizardSection.times`, never below
## `WizardSection.LEAST_BP` of the stat), so a wizard's health shrinks as it grows (`WizardBoosts`).

## The wizard's stat it changes (`WizardSection.STATS`).
@export var stat: StringName = &""
## How much more of it a rank gives, in basis points (10000 = twice as much; 500 = +5%); below 0, how
## much less (-2500 = × 0.75). Never 0, never below `MOST_LESS_BP`.
@export_range(-9000, 10000, 1) var share_bp: int = 500

## The most a rank may take away, in basis points (× 0.1 of the stat left).
const MOST_LESS_BP: int = -9000


func new_section() -> RulingSection:
	return WizardSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: WizardSection = into as WizardSection
	if section == null or rank < 1 or not WizardSection.STATS.has(stat):
		return
	section.add(stat, share_bp * rank)


## A stat the wizard has not, or a share that changes nothing (0), more than doubles it or takes more
## than nine tenths of it away.
func problems(owner: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not WizardSection.STATS.has(stat):
		out.append("%s has a wizard effect of '%s', not one of %s." % [owner, stat, ", ".join(WizardSection.STATS)])
	if share_bp == 0 or share_bp < MOST_LESS_BP or share_bp > 10000:
		out.append("%s has a wizard effect of %d basis points, not %d to 10000 and not 0." % [owner, share_bp, MOST_LESS_BP])
	return out
