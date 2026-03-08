FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS base
WORKDIR /app
EXPOSE 8080

FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src
COPY src/Piranha/ ./Piranha/
WORKDIR /src/Piranha
RUN dotnet publish -c Release -o /app/publish

FROM base AS final
WORKDIR /app
COPY --from=build /app/publish .

# Ensure /data exists and is writable by the non-root app user
RUN mkdir -p /data && chown $APP_UID:$APP_UID /data

# SQLite DB + uploaded media live on the mounted volume
ENV ASPNETCORE_URLS=http://+:8080
ENV ASPNETCORE_ENVIRONMENT=Production
ENV ConnectionStrings__piranha="Filename=/data/piranha.db;Cache=Shared"
ENV ConnectionStrings__piranha_identity="Filename=/data/piranha-identity.db;Cache=Shared"

ENTRYPOINT ["dotnet", "Piranha.Site.dll"]
