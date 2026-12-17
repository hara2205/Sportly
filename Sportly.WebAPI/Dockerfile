FROM mcr.microsoft.com/dotnet/sdk:8.0.408 AS build
WORKDIR /src
COPY Sportly.Model/ Sportly.Model/
COPY Sportly.Common.Services/ Sportly.Common.Services/
COPY Sportly.Services/ Sportly.Services/
COPY Sportly.WebAPI/ Sportly.WebAPI/
RUN dotnet publish Sportly.WebAPI/Sportly.WebAPI.csproj -c Release -o /app --no-self-contained

FROM mcr.microsoft.com/dotnet/aspnet:8.0.15
WORKDIR /app
COPY --from=build /app .
RUN mkdir -p /app/App_Data/courts && chown -R app:app /app/App_Data
USER app
ENTRYPOINT ["dotnet", "Sportly.WebAPI.dll"]
