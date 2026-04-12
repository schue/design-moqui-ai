.PHONY: plan tasks all

# Generate PLAN.md from ROUGH_PLAN.md (development strategy)
plan:
	pi \
		"Read ROUGH_PLAN.md, study pi-mono sources (sdk.md, extensions.md) and moqui-framework structure. Create a PLAN.md document outlining the development strategy with: core architecture mapping table, phased development approach, key technical decisions, dependencies/integrations, and success criteria. Use the wiki directory to manage research and references to subprojects related to the development effort in ROUGH_PLAN.md. Keep the final PLAN.md concise. It should contain the necessary and sufficient information to successfully guide the creation of a new Moqui Pi component."

# Generate TASK_LIST.md from both ROUGH_PLAN.md and PLAN.md
tasks:
	pi \
		"Read ROUGH_PLAN.md for architectural concepts and PLAN.md for the detailed strategy. Create a TASK_LIST.md with concrete actionable tasks organized by phase, including milestone checklists."

# Generate both documents (run plan first, then tasks)
all: plan tasks
