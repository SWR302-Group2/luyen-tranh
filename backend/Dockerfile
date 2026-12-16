FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY . .
RUN dotnet publish LuyenTranh.API/LuyenTranh.API.csproj -c Release -o /app

FROM build AS migration
RUN dotnet tool restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
ENV ASPNETCORE_HTTP_PORTS=10000
EXPOSE 10000
COPY --from=build /app .
USER $APP_UID
ENTRYPOINT ["dotnet", "LuyenTranh.API.dll"]
