# Study-agnostic Shiny app template for Posit Connect or Shiny Server.
# Copy into <StudyRepo>/deploy/<AppName>/app.R and customize `title` and `customSettings`.
# Configure storage via FOUNDER_* and AWS_* environment variables (never hardcode secrets).

library(shiny)
library(FounderData)
library(foundrShiny)

options(shiny.sanitize.errors = FALSE)

# Prewarm small pinned metadata from S3 (no-op when FOUNDER_DATA_BACKEND = "local")
FounderData::prewarm_on_boot()
store <- FounderData::foundrStore()

customSettings <- list(
  help      = FounderData::local_path("help.md", must_exist = FALSE),
  condition = "condition",   # study-specific (e.g., "diet", "condition")
  group     = "module",      # study-specific (optional; set NULL if unused)
  entrykey  = "Founder",     # study-specific (optional)
  dataset   = readRDS(FounderData::local_path("datasets.rds"))
)

title <- "Founder Study Explorer"

ui <- shiny::fluidPage(
  shiny::titlePanel(title),
  shiny::sidebarLayout(
    shiny::sidebarPanel(
      foundrShiny::panelInput("panel"),
      foundrShiny::entryInput("entry")
    ),
    shiny::mainPanel(foundrShiny::panelOutput("panel"))
  )
)

server <- function(input, output, session) {
  entry <- foundrShiny::entryServer("entry", customSettings)
  foundrShiny::panelServer(
    "panel",
    traitData = store,
    traitSignal = store,
    traitStats = store,
    customSettings = customSettings,
    traitModule = store,
    entry = entry
  )
  session$allowReconnect(TRUE)
}

shiny::shinyApp(ui, server)
