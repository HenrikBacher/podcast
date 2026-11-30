# Build stage
# Same Ubuntu release as the runtime image, so the NativeAOT binary links against the
# glibc it will run on.
FROM mcr.microsoft.com/dotnet/sdk:11.0-resolute-aot AS build
WORKDIR /src
COPY src/DrPodcast.csproj src/
RUN dotnet restore src/DrPodcast.csproj -r linux-x64
COPY src/ src/
COPY site/ site/
RUN dotnet publish src/DrPodcast.csproj -c Release -r linux-x64 \
    -p:DebugType=none -p:StripSymbols=true -o /out
# The runtime image has no shell, so lay out /app here (output/ included) and copy it
# across in one go.
RUN mkdir -p /app/output && cp /out/DrPodcast /app/ && cp -r site /app/site

# Runtime stage
# Chiseled Ubuntu: only the native libraries .NET needs, no shell, wget or package
# manager. The AOT binary needs neither ICU (InvariantGlobalization) nor tzdata (Danish
# local time is computed in code), so the plain variant is enough.
FROM mcr.microsoft.com/dotnet/runtime-deps:11.0-resolute-chiseled
COPY --from=build --chown=99:100 /app /app
WORKDIR /app
USER 99:100

EXPOSE 8080
ENV ASPNETCORE_HTTP_PORTS=8080 \
    BASE_URL=http://localhost:8080 \
    REFRESH_INTERVAL_MINUTES=15
# The app probes itself (see the "healthcheck" branch in Program.cs).
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["./DrPodcast", "healthcheck"]
ENTRYPOINT ["./DrPodcast"]
