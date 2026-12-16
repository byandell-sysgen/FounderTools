# Study-agnostic Shiny app template for Posit Connect or Shiny Server.
# Copy into <StudyRepo>/deploy/<AppName>/app.R and customize `title` and `customSettings`.
# Configure storage via FOUNDR_* and AWS_* environment variables (never hardcode secrets).

library(shiny)
library(foundrData)
library(foundrShiny)

options(shiny.sanitize.errors = FALSE)

# Prewarm small pinned metadata from S3 (no-op when FOUNDR_DATA_BACKEND = "local")
foundrData::prewarm_on_boot()
store <- foundrData::foundrStore()

customSettings <- list(
  help      = foundrData::local_path("help.md", must_exist = FALSE),
  condition = "condition",   # study-specific (e.g., "diet", "condition")
  group     = "module",      # study-specific (optional; set NULL if unused)
  entrykey  = "Founder",     # study-specific (optional)
  dataset   = readRDS(foundrData::local_path("datasets.rds"))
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
