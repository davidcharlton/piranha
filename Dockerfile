FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS base
WORKDIR /app
EXPOSE 8080

FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src
COPY src/ReallySmall.Sites/ ./ReallySmall.Sites/
WORKDIR /src/ReallySmall.Sites
RUN dotnet publish -c Release -o /app/publish

FROM base AS final
WORKDIR /app
COPY --from=build /app/publish .

# SQLite DB + uploaded media live on the mounted volume
ENV ASPNETCORE_URLS=http://+:8080
ENV ASPNETCORE_ENVIRONMENT=Production
ENV ConnectionStrings__piranha="Filename=/data/piranha.db"

ENTRYPOINT ["dotnet", "ReallySmall.Sites.dll"]
