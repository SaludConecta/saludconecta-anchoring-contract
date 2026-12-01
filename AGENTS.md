# AGENTS.md: saludconecta-anchoring-contract

## Contexto del proyecto
SaludConecta es una capa de interoperabilidad clínica para la red del MINSA. Lee información de los sistemas de historia clínica (SIHCE) mediante HL7 FHIR en modo solo lectura y la presenta a profesionales autorizados (portal web) y a pacientes (app móvil). El paciente controla quién accede mediante consentimientos, y todo acceso queda auditado con evidencia verificable.

Es un proyecto académico (curso Arquitecturas Emergentes, UPC) que se desarrolla **como si fuera real**. El entregable es un **MVP demostrable**: las fuentes FHIR son servidores simulados y **todos los datos son ficticios**.

Arquitectura: 5 microservicios .NET (uno por bounded context), cada uno con su **propia base de datos PostgreSQL**, comunicados por REST (síncrono) y eventos en RabbitMQ con patrón Outbox (asíncrono), detrás de un API Gateway (YARP).

| Servicio | Responsabilidad |
|---|---|
| `saludconecta-iam-service` | Cuentas, sesiones, roles, establecimientos, emisión de JWT |
| `saludconecta-consent-service` | Solicitudes de acceso, consentimientos (event sourcing), acceso de emergencia, auditoría de accesos, cadena de hashes, anclaje blockchain, notificaciones |
| `saludconecta-integration-service` | Conectores FHIR, normalización, ODS por red, hash por recurso, documentos |
| `saludconecta-consultation-service` | Búsqueda de pacientes, resumen, historial, resultados y tendencias, documentos y referencias, asistente de IA, glosario |
| `saludconecta-alerts-service` | Reglas de inconsistencia, alertas priorizadas, revisión profesional |
| `saludconecta-api-gateway` | Enrutamiento, validación de JWT, rate limiting, CORS |
| `saludconecta-anchoring-contract` | Contrato Solidity de anclaje de hashes raíz (Hardhat) |
| `saludconecta-web-app` | Portal Clínico Web (Angular) para profesionales y administradores |
| `saludconecta-mobile-app` | App del paciente (Flutter, Android) |
| `saludconecta-contracts` | **Fuente de verdad compartida**: OpenAPI, eventos, features Gherkin, inventario de pantallas, datos semilla y entorno local (Docker Compose) |

Todos los repos se clonan lado a lado en una misma carpeta; los contratos están en `../saludconecta-contracts/`.

## Este repositorio
Contrato inteligente en **Solidity** que registra, una vez al día, el **hash raíz** (raíz Merkle con salt) de las evidencias de integridad de Consent & Traceability. Las evidencias son los eventos de consentimiento y los registros de acceso. El contrato funciona como un testigo externo: permite comprobar que el operador no reescribió la cadena de hashes.

Lo usa el `BlockchainAnchorAdapter` de `saludconecta-consent-service` mediante JSON-RPC (Nethereum).

Trazabilidad: CON12, TS017, US029, RF-22, decisión "Verificación de integridad" (4.1.4).

## Qué se publica y qué no
- **Solo** `bytes32 root` por periodo (día UTC), más el bloque y el timestamp.
- **Nunca** datos personales, datos clínicos, hashes individuales de eventos ni el salt.

## Stack
- **Solidity ^0.8.24** y **Hardhat** (versión fijada en `package.json`), con TypeScript.
- Red local: **Hardhat Network** (`npx hardhat node`, puerto 8545, chainId 31337). En producción, una red pública EVM (por definir), migrable a una red permisionada del sector salud.
- Tests: en Solidity (`<Contrato>.t.sol`, según 7.1.3) y en TypeScript para el script de despliegue.
- Sin dependencias externas, salvo OpenZeppelin si hace falta (`Ownable` o `AccessControl`).

## Comandos
```bash
npm ci
npx hardhat compile
npx hardhat test
npx hardhat node                                          # nodo local para el consent-service
npx hardhat run scripts/deploy.ts --network localhost     # despliega y escribe deployments/localhost.json (dirección + ABI + chainId)
```

El perfil `blockchain` de `../saludconecta-contracts/local-env/docker-compose.yml` monta este repo, ejecuta `hardhat node` y luego `scripts/deploy.ts`. Por eso `hardhat.config.ts` debe definir la red `localhost` (`http://127.0.0.1:8545`) y el script debe funcionar sin interacción. El consent-service lee `deployments/localhost.json`. La cuenta `anchorer` en local es la cuenta #0 de prueba de Hardhat.

## Diseño del contrato `IntegrityAnchor`
```solidity
function anchor(uint64 periodId, bytes32 root) external;        // solo la cuenta "anchorer"
function getAnchor(uint64 periodId) external view returns (bytes32 root, uint64 anchoredAt, uint256 blockNumber);
function isAnchored(uint64 periodId) external view returns (bool);
event RootAnchored(uint64 indexed periodId, bytes32 root, uint64 anchoredAt);
```
- `periodId` = días desde la época Unix (UTC).
- **Inmutable:** un periodo anclado no se puede sobrescribir (`revert PeriodAlreadyAnchored`). No hay funciones de borrado ni de edición.
- `root` no puede ser cero (`revert InvalidRoot`).
- Rol `anchorer` asignado en el constructor; el owner puede rotarlo (`setAnchorer`).
- Errores con *custom errors*, no con strings largos. Gas mínimo: un `mapping(uint64 => Anchor)`.

## Estructura
```
contracts/IntegrityAnchor.sol
test/IntegrityAnchor.t.sol
scripts/deploy.ts
deployments/          # salida del despliegue (dirección + ABI) que consume consent-service
```

## Convenciones
- Solidity Style Guide: contratos en PascalCase, funciones y variables en camelCase, constantes en `UPPER_SNAKE_CASE`, eventos en PascalCase.
- NatSpec (`/// @notice`) en todas las funciones públicas.
- Claves privadas **solo** por variables de entorno (`ANCHORER_PRIVATE_KEY`). Nunca en el código ni en `hardhat.config.ts`. En local se usan las cuentas de prueba de Hardhat.

## Git y flujo de trabajo
- **GitFlow**: `main`, `develop`, `feature/<id>-<descripcion>` (ej. `feature/US008-consent-grant`), `release/<semver>`, `hotfix/<descripcion>`. Las ramas feature se crean desde `develop`.
- **Conventional Commits** en inglés: `feat(consent): add revoke endpoint`. No se aceptan mensajes como "cambios" o "update".
- Toda integración a `develop` o `main` es por pull request, con build y tests en verde en GitHub Actions.

## Definición de terminado
- [ ] Tests de: anclaje correcto, rechazo de doble anclaje, rechazo de root cero, rechazo de una cuenta no autorizada, rotación del anchorer y emisión del evento.
- [ ] `deployments/localhost.json` actualizado si cambia el ABI. Avisar a consent-service.

## Lo que el agente NO debe hacer
- Agregar almacenamiento de datos que no sean hashes raíz, ni funciones para modificar o borrar anclajes.
- Cambiar el ABI sin actualizar `deployments/` y avisar.
- Hacer `upgradeable` el contrato: la inmutabilidad es parte de la garantía.
