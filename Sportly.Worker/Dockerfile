FROM mcr.microsoft.com/dotnet/sdk:8.0.408 AS build
WORKDIR /src
COPY Sportly.Common.Services/ Sportly.Common.Services/
COPY Sportly.Worker/ Sportly.Worker/
RUN dotnet publish Sportly.Worker/Sportly.Worker.csproj -c Release -o /app --no-self-contained

FROM mcr.microsoft.com/dotnet/runtime:8.0.15
WORKDIR /app
COPY --from=build /app .
USER app
ENTRYPOINT ["dotnet", "Sportly.Worker.dll"]
