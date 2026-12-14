# Development instance with the Jinks generator (scripts/generate.*); never used in production.
# XARs in xar/ (not in git) are prepared by prepare_jinks / Initialize-Jinks in scripts/lib.*.
FROM duncdrum/existdb:6.4.1@sha256:3c5f83dd312892777fa18f64bf892b21a7c3081e92a7259bdf949bf0f4afe739
USER root
COPY xar/*.xar /exist/autodeploy/
EXPOSE 8080
