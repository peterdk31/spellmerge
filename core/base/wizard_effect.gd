class_name WizardEffect
extends MetaEffect
## A meta effect that makes every seat's wizard a little stronger (docs/milestones/meta-progression.md,
## "An unlock or an upgrade is one folder"; MP10, the tome; the owner, 2026-12-15: "Base stats can be
## increased at a tome", small boosts): `share_bp` basis points more of one of a wizard's base stats
## (`stat`, one of `WizardSection.STATS`: 500 is +5%) a rank built, written into the ruling's `wizard`
## section (`WizardSection`), shares of one stat added. Read by Player as it stands a seat's wizard.
## The tome's four entries (content/meta/vitality, might, focus, stride) are each one.
## Raise-only for now (`share_bp` 1 or more): a pact that lowers a wizard's stat (the plan's "most
## health × 0.75") needs a lowering path in `WizardBoosts` (a Health that shrinks) with it.

## The wizard's stat it raises (`WizardSection.STATS`).
@export var stat: StringName = &""
## How much more of it a rank gives, in basis points (10000 = twice as much; 500 = +5%).
@export_range(1, 10000, 1) var share_bp: int = 500


func new_section() -> RulingSection:
	return WizardSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: WizardSection = into as WizardSection
	if section == null or rank < 1 or not WizardSection.STATS.has(stat):
		return
	section.add(stat, share_bp * rank)


## A stat the wizard has not, or a share that adds nothing (or more than doubles it).
func problems(owner: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not WizardSection.STATS.has(stat):
		out.append("%s has a wizard effect of '%s', not one of %s." % [owner, stat, ", ".join(WizardSection.STATS)])
	if share_bp < 1 or share_bp > 10000:
		out.append("%s has a wizard effect of %d basis points, not 1 to 10000." % [owner, share_bp])
	return out
