ARG BUILDPLATFORM
ARG SERVICE=Gateway/MatrimonialSaaS.Gateway

FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:9.0 AS build
ARG SERVICE
WORKDIR /src

COPY api/Directory.Build.props ./api/
COPY api/src/Tools/DataMigrator/DataMigrator.csproj api/src/Tools/DataMigrator/
COPY api/src/Clients/MatrimonialSaaS.Clients.Tenant/MatrimonialSaaS.Clients.Tenant.csproj api/src/Clients/MatrimonialSaaS.Clients.Tenant/
COPY api/src/Clients/MatrimonialSaaS.Clients.Subscription/MatrimonialSaaS.Clients.Subscription.csproj api/src/Clients/MatrimonialSaaS.Clients.Subscription/
COPY api/src/Clients/MatrimonialSaaS.Clients.Profile/MatrimonialSaaS.Clients.Profile.csproj api/src/Clients/MatrimonialSaaS.Clients.Profile/
COPY api/src/Clients/MatrimonialSaaS.Clients.Notification/MatrimonialSaaS.Clients.Notification.csproj api/src/Clients/MatrimonialSaaS.Clients.Notification/
COPY api/src/Clients/MatrimonialSaaS.Clients.Match/MatrimonialSaaS.Clients.Match.csproj api/src/Clients/MatrimonialSaaS.Clients.Match/
COPY api/src/Shared/MatrimonialSaaS.Shared.Bootstrap/MatrimonialSaaS.Shared.Bootstrap.csproj api/src/Shared/MatrimonialSaaS.Shared.Bootstrap/
COPY api/src/Clients/MatrimonialSaaS.Clients.Billing/MatrimonialSaaS.Clients.Billing.csproj api/src/Clients/MatrimonialSaaS.Clients.Billing/
COPY api/src/Clients/MatrimonialSaaS.Clients.Chat/MatrimonialSaaS.Clients.Chat.csproj api/src/Clients/MatrimonialSaaS.Clients.Chat/
COPY api/src/Shared/MatrimonialSaaS.Shared.Infrastructure/MatrimonialSaaS.Shared.Infrastructure.csproj api/src/Shared/MatrimonialSaaS.Shared.Infrastructure/
COPY api/src/Clients/MatrimonialSaaS.Clients.Identity/MatrimonialSaaS.Clients.Identity.csproj api/src/Clients/MatrimonialSaaS.Clients.Identity/
COPY api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Tests/MatrimonialSaaS.Services.Billing.Tests.csproj api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Tests/
COPY api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Tests/MatrimonialSaaS.Services.Notification.Tests.csproj api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Tests/
COPY api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Tests/MatrimonialSaaS.Services.Identity.Tests.csproj api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Tests/
COPY api/src/Shared/MatrimonialSaaS.Shared.Contracts/MatrimonialSaaS.Shared.Contracts.csproj api/src/Shared/MatrimonialSaaS.Shared.Contracts/
COPY api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Infrastructure/MatrimonialSaaS.Services.Chat.Infrastructure.csproj api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Infrastructure/
COPY api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Core/MatrimonialSaaS.Services.Identity.Core.csproj api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Core/
COPY api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Tests/MatrimonialSaaS.Services.Chat.Tests.csproj api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Tests/
COPY api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Infrastructure/MatrimonialSaaS.Services.Notification.Infrastructure.csproj api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Infrastructure/
COPY api/src/Gateway/MatrimonialSaaS.Gateway.Tests/MatrimonialSaaS.Gateway.Tests.csproj api/src/Gateway/MatrimonialSaaS.Gateway.Tests/
COPY api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Tests/MatrimonialSaaS.Services.Tenant.Tests.csproj api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Tests/
COPY api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Core/MatrimonialSaaS.Services.Chat.Core.csproj api/src/Services/Chat/MatrimonialSaaS.Services.Chat.Core/
COPY api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Infrastructure/MatrimonialSaaS.Services.Billing.Infrastructure.csproj api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Infrastructure/
COPY api/src/Services/Billing/MatrimonialSaaS.Services.Billing.API/MatrimonialSaaS.Services.Billing.API.csproj api/src/Services/Billing/MatrimonialSaaS.Services.Billing.API/
COPY api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Core/MatrimonialSaaS.Services.Notification.Core.csproj api/src/Services/Notification/MatrimonialSaaS.Services.Notification.Core/
COPY api/src/Services/Chat/MatrimonialSaaS.Services.Chat.API/MatrimonialSaaS.Services.Chat.API.csproj api/src/Services/Chat/MatrimonialSaaS.Services.Chat.API/
COPY api/src/Services/Identity/MatrimonialSaaS.Services.Identity.API/MatrimonialSaaS.Services.Identity.API.csproj api/src/Services/Identity/MatrimonialSaaS.Services.Identity.API/
COPY api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Core/MatrimonialSaaS.Services.Tenant.Core.csproj api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Core/
COPY api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Infrastructure/MatrimonialSaaS.Services.Tenant.Infrastructure.csproj api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.Infrastructure/
COPY api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Core/MatrimonialSaaS.Services.Billing.Core.csproj api/src/Services/Billing/MatrimonialSaaS.Services.Billing.Core/
COPY api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.API/MatrimonialSaaS.Services.Tenant.API.csproj api/src/Services/Tenant/MatrimonialSaaS.Services.Tenant.API/
COPY api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Infrastructure/MatrimonialSaaS.Services.Identity.Infrastructure.csproj api/src/Services/Identity/MatrimonialSaaS.Services.Identity.Infrastructure/
COPY api/src/Services/Notification/MatrimonialSaaS.Services.Notification.API/MatrimonialSaaS.Services.Notification.API.csproj api/src/Services/Notification/MatrimonialSaaS.Services.Notification.API/
COPY api/src/Gateway/MatrimonialSaaS.Gateway/MatrimonialSaaS.Gateway.csproj api/src/Gateway/MatrimonialSaaS.Gateway/
COPY api/src/Services/Match/MatrimonialSaaS.Services.Match.Infrastructure/MatrimonialSaaS.Services.Match.Infrastructure.csproj api/src/Services/Match/MatrimonialSaaS.Services.Match.Infrastructure/
COPY api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.API/MatrimonialSaaS.Services.Subscription.API.csproj api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.API/
COPY api/src/Services/Match/MatrimonialSaaS.Services.Match.API/MatrimonialSaaS.Services.Match.API.csproj api/src/Services/Match/MatrimonialSaaS.Services.Match.API/
COPY api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Infrastructure/MatrimonialSaaS.Services.Subscription.Infrastructure.csproj api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Infrastructure/
COPY api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Tests/MatrimonialSaaS.Services.Subscription.Tests.csproj api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Tests/
COPY api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Core/MatrimonialSaaS.Services.Subscription.Core.csproj api/src/Services/Subscription/MatrimonialSaaS.Services.Subscription.Core/
COPY api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Core/MatrimonialSaaS.Services.Profile.Core.csproj api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Core/
COPY api/src/Services/Match/MatrimonialSaaS.Services.Match.Tests/MatrimonialSaaS.Services.Match.Tests.csproj api/src/Services/Match/MatrimonialSaaS.Services.Match.Tests/
COPY api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Tests/MatrimonialSaaS.Services.Profile.Tests.csproj api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Tests/
COPY api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Infrastructure/MatrimonialSaaS.Services.Profile.Infrastructure.csproj api/src/Services/Profile/MatrimonialSaaS.Services.Profile.Infrastructure/
COPY api/src/Services/Match/MatrimonialSaaS.Services.Match.Core/MatrimonialSaaS.Services.Match.Core.csproj api/src/Services/Match/MatrimonialSaaS.Services.Match.Core/
COPY api/src/Services/Profile/MatrimonialSaaS.Services.Profile.API/MatrimonialSaaS.Services.Profile.API.csproj api/src/Services/Profile/MatrimonialSaaS.Services.Profile.API/

RUN PROJECT_DIR="/src/api/src/${SERVICE}" && PROJECT_FILE="${PROJECT_DIR}/${SERVICE##*/}.csproj" && dotnet restore "$PROJECT_FILE" --runtime linux-arm64

COPY api/ ./api/

RUN PROJECT_DIR="/src/api/src/${SERVICE}" && PROJECT_FILE="${PROJECT_DIR}/${SERVICE##*/}.csproj" && dotnet publish "$PROJECT_FILE" -c Release -a arm64 -o /app /p:UseAppHost=false --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS final
ARG SERVICE
ENV SERVICE=${SERVICE}
ENV ASPNETCORE_URLS=http://+:8080
WORKDIR /app
COPY --from=build /app ./
RUN chown -R app:app /app
EXPOSE 8080
USER app
ENTRYPOINT ["/bin/sh", "-c", "exec dotnet \"/app/$(basename \"$SERVICE\").dll\""]
