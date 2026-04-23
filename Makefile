.PHONY: plan tasks all

#PI=pi
PI_IMAGE=pi-mono-ai
export PI_IMAGE
PI=~/src/brainfood/ai-util/run.sh

# Generate PLAN.md from ROUGH_PLAN.md (development strategy)
plan:
	$(PI) \
		"Index the sources with qmd, read ROUGH_PLAN.md, search related sources and then create a PLAN.md document outlining the development strategy with: core architecture mapping table, phased development approach, key technical decisions, dependencies/integrations, and success criteria. Use the wiki directory to manage research and references to subprojects related to the development effort in ROUGH_PLAN.md. Keep the final PLAN.md concise."

# Generate TASK_LIST.md from both ROUGH_PLAN.md and PLAN.md
tasks:
	$(PI) \
		"Read ROUGH_PLAN.md for architectural concepts and PLAN.md for the detailed strategy. Create a TASK_LIST.md with concrete actionable tasks organized by phase, including milestone checklists, to fully implement the described system."

# Generate both documents (run plan first, then tasks)
all: plan tasks
