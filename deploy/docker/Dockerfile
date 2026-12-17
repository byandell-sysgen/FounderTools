FROM rocker/shiny-verse:4.4

# System libraries for paws.storage, fst, filelock, and curl/xml2
RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Founder suite packages from GitHub (pin tags/SHAs in study repos)
RUN Rscript -e 'install.packages(c("remotes", "fst", "data.table", "paws.storage", "filelock", "future", "future.apply", "promises"), repos = "https://cloud.r-project.org")' \
    && Rscript -e 'remotes::install_github(c("byandell-sysgen/foundr", "byandell-sysgen/FounderData", "byandell-sysgen/foundrShiny"), upgrade = "never")'

# Prepare app directory and persistent disk cache mount point
RUN mkdir -p /srv/shiny-server/app /cache \
    && chown -R shiny:shiny /srv/shiny-server /cache

# Copy study app.R from the build context (supply your parameterized app.R)
COPY app.R /srv/shiny-server/app/app.R
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

ENV FOUNDER_CACHE_DIR=/cache

EXPOSE 3838

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
