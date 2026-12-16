# Guía: Business Central en contenedor y sandbox en línea con Microsoft Entra

> KOSMOS Fiscal AI MX · Parte de KOSMOS TEK Software Grupo · uso interno

Hay dos formas de probar la extensión en un Business Central de verdad. Se complementan:

| | Contenedor en GitHub Actions | Sandbox en línea con Entra |
|---|---|---|
| Qué es | Un Business Central completo (localización México) que se crea en un servidor Windows de GitHub y se borra al terminar | Un ambiente de prueba en tu tenant de Business Central en línea |
| Para qué sirve | Correr las **pruebas AL** y tomar **capturas reales** en cada cambio | Ver la extensión en **tu** tenant, dar demos y probar con usuarios reales |
| Credenciales | Ninguna (usuario aleatorio de un solo uso) | Una aplicación de Microsoft Entra, de preferencia **sin secreto** (credencial federada) |
| Costo | Gratis (el repositorio es público) | Incluido en tu tenant de Business Central |
| Tiempo | 30 a 50 minutos por corrida | 2 a 5 minutos por instalación |
| Flujo | `.github/workflows/bc-contenedor.yml` | `.github/workflows/bc-sandbox.yml` |

**Regla de oro:** nunca pegues contraseñas, secretos ni tokens en un chat, un correo o el código. Van en GitHub (Settings › Environments) o, mejor, no existen (credencial federada).

---

## Parte 1. Contenedor de Business Central en GitHub Actions

### 1.1 Qué hace el flujo

1. **Compilar (Linux).** Compila las dos ediciones y la app de pruebas con el compilador AL oficial (`tools/bc/compilar.sh`).
2. **Instalar BcContainerHelper.** Es el módulo de PowerShell de Microsoft para crear contenedores de Business Central.
3. **Crear el contenedor.** Descarga el «artefacto» de Business Central (sandbox, México; por omisión **BC 21.5 y la última**, en paralelo) y levanta el servidor con el kit de pruebas (Test Runner y Library Assert). El usuario es `admin` con una contraseña aleatoria que no aparece en el log.
4. **Instalar** el asistente Kosmo (app KOSMOS Business Assistant, va primero porque Fiscal AI MX depende de él), la extensión (edición Empresarial) y la app de pruebas.
5. **Correr las pruebas AL.** Todas las pruebas de `bc-extension/test`. Si una falla, el flujo queda en rojo y dice cuál.
6. **Capturas reales.** Abre el cliente web con Playwright y fotografía la bandeja, los términos, la autonomía, la configuración y más.
7. **Borrar el contenedor.**

### 1.2 Cómo correrlo

Corre solo cuando cambia algo en `bc-extension/`. Para correrlo a mano:

1. En GitHub abre el repositorio › **Actions** › **Business Central en contenedor**.
2. Pulsa **Run workflow**.
3. Elige la versión de Business Central (deja `ambas` para probar BC 21.5, la mínima soportada, y la última; o escribe una, como `24.5`) y si quieres capturas.
4. Pulsa **Run workflow** otra vez y espera de 30 a 50 minutos.

Desde la terminal, con `gh`:

```bash
gh workflow run "Business Central en contenedor" -f version=ambas -f capturas=true
```

### 1.3 Cómo ver los resultados

- En la corrida, cada paso muestra su detalle. «Correr las pruebas AL» lista cada prueba con ✓ o ✗.
- Al final de la página, en **Artifacts**, descarga **resultados-business-central**:
  - `pruebas-al.xml`: resultado de las pruebas (formato xUnit).
  - `capturas/real-*.png`: capturas **reales** del cliente web.
- La rama **`capturas-business-central`** guarda siempre los resultados y las capturas de la última corrida en `main`, para verlos en GitHub sin descargar nada.
- Desde la terminal:

```bash
gh run download --name resultados-business-central
```

### 1.4 Hacerlo en tu propia PC (opcional, para aprender)

Necesitas Windows 10/11 Pro o Windows Server con **Docker Desktop en modo Windows containers**, 16 GB de RAM y unos 40 GB libres. En PowerShell como administrador:

```powershell
Install-Module BcContainerHelper -Force
$cred = Get-Credential admin   # tú escoges la contraseña; se queda en tu PC
$url  = Get-BcArtifactUrl -type Sandbox -country mx -version 21.5 -select Latest
New-BcContainer -accept_eula -containerName kfa -artifactUrl $url -auth NavUserPassword -Credential $cred -updateHosts -includeTestToolkit -includeTestFrameworkOnly
```

Luego abre `http://kfa/BC/?tenant=default` en el navegador (los artefactos *sandbox* son multiinquilino; sin `?tenant=default` no te deja entrar). Para instalar la extensión y correr las pruebas:

```powershell
Publish-BcContainerApp -containerName kfa -appFile ".\Kosmos Tek Software ©_KOSMOS Business Assistant ©_1.1.0.0.app" -skipVerification -sync -install
Publish-BcContainerApp -containerName kfa -appFile ".\KOSMOS TEK_KOSMOS Fiscal AI MX_Empresarial_1.1.0.0.app" -skipVerification -sync -install
Publish-BcContainerApp -containerName kfa -appFile ".\KOSMOS TEK_KOSMOS Fiscal AI MX - Pruebas_1.1.0.0.app" -skipVerification -sync -install
Run-TestsInBcContainer -containerName kfa -credential $cred -extensionId b7e1c9a4-2f5d-4c3b-9a8e-1d6f0e4a7c52 -detailed
```

Para borrarlo: `Remove-BcContainer kfa`. Los `.app` salen de `tools/bc/compilar.sh` o del artefacto `apps` de cualquier corrida.

También puedes conectar VS Code (extensión AL Language) al contenedor para depurar: en `launch.json` usa `"server": "http://kfa"`, `"serverInstance": "BC"` y `"authentication": "UserPassword"`.

### 1.5 Problemas frecuentes

| Síntoma | Causa | Qué hacer |
|---|---|---|
| «Crear el contenedor» tarda mucho | Descarga del artefacto (varios GB) | Es normal la primera vez de cada versión |
| Falla al crear el contenedor por la imagen de Windows | La imagen genérica no coincide con el sistema del runner | Cambia `runs-on` a otra versión de Windows Server o actualiza BcContainerHelper |
| Una prueba AL falla | Un cambio rompió una regla | Abre el paso «Correr las pruebas AL», busca la ✗ y el mensaje |
| «The path for XUnitResultFileName … is not shared with the container» | El archivo de resultados debe estar en una carpeta compartida | Usa `C:\ProgramData\BcContainerHelper\Extensions\<contenedor>\` (el flujo ya lo hace) |
| «You cannot sign in due to a technical issue» en el navegador | Los artefactos *sandbox* son multiinquilino y falta el inquilino (en el registro de eventos: `NavTenantNotFoundException`) | Entra por `http://<contenedor>/BC/?tenant=default` (el flujo ya lo hace). Para ver la causa de un error así: `Get-BcContainerEventLog -containerName kfa` |
| No hay capturas | El paso de capturas es «mejor esfuerzo» y no tumba el flujo | Revisa su log; el cliente web a veces tarda en abrir |

---

## Parte 2. Sandbox en línea con una aplicación de Microsoft Entra

Necesitas ser **administrador** del tenant de Business Central y poder registrar aplicaciones en Microsoft Entra (rol *Cloud Application Administrator* o *Global Administrator*).

### 2.1 Crear el sandbox (si aún no existe)

1. Entra al **centro de administración de Business Central**: `https://businesscentral.dynamics.com/<tu-tenant>/admin`.
2. **Environments** › **New**.
3. Tipo **Sandbox**, país **MX**, nombre por ejemplo `Sandbox`. Puedes copiarlo de producción o crearlo con datos de demostración (CRONUS).
4. Anota el **nombre** exacto del ambiente.

### 2.2 Registrar la aplicación en Microsoft Entra

1. Entra a `https://entra.microsoft.com` › **Entra ID** › **App registrations** › **New registration**.
2. Nombre: `KOSMOS Fiscal AI MX · despliegue`. Tipo de cuenta: **sólo este directorio** (single tenant). Sin URI de redirección.
3. Al crearla, copia dos datos de la página **Overview**:
   - **Application (client) ID** → será `BC_CLIENT_ID`.
   - **Directory (tenant) ID** → será `BC_TENANT_ID`.

   Estos dos datos **no son secretos**.
4. **API permissions** › **Add a permission** › **Microsoft APIs** › **Dynamics 365 Business Central** › **Application permissions**. Marca:
   - `AdminCenter.ReadWrite.All` (instalar extensiones);
   - `Automation.ReadWrite.All` y `API.ReadWrite.All` (opcionales, para automatizar dentro del ambiente).
5. Pulsa **Grant admin consent for &lt;tu tenant&gt;** y confirma. Todas deben quedar con la palomita verde.

### 2.3 Credencial: sin secreto (recomendado)

Con una **credencial federada**, GitHub demuestra ante Microsoft que el flujo viene de este repositorio. No hay contraseña que guardar, rotar ni que se pueda filtrar.

1. En la aplicación: **Certificates & secrets** › pestaña **Federated credentials** › **Add credential**.
2. Escenario: **GitHub Actions deploying Azure resources**.
3. Llena:
   - Organization: `kosmos-tek`
   - Repository: `kosmos-fiscal-ai-mx`
   - Entity type: **Environment**
   - GitHub environment name: `bc-sandbox`
   - Name: `github-bc-sandbox`
4. Guarda. El *subject* queda como `repo:kosmos-tek/kosmos-fiscal-ai-mx:environment:bc-sandbox`.

**Alternativa con secreto** (sólo si no puedes usar la federada): **Certificates & secrets** › **New client secret**, con caducidad de 6 meses. Copia el **Value** una sola vez y pégalo directo en GitHub (paso 2.6), nunca en otro lado.

### 2.4 Autorizar la aplicación en el centro de administración

1. En el centro de administración de Business Central, abre **Authorized Microsoft Entra apps**.
2. **Authorize Microsoft Entra app**, pega el **Application (client) ID** y confirma.
3. Si no muestra «Granted», da el consentimiento desde ahí. Puede tardar unos minutos en verse.

### 2.5 Dar permisos dentro del sandbox

1. Abre el sandbox en Business Central y busca la página **Microsoft Entra applications** (en versiones anteriores, «Aplicaciones de Azure Active Directory»).
2. **New**:
   - Client ID: el de tu aplicación.
   - Description: `KOSMOS · despliegue`.
   - State: **Enabled**.
3. En **User Permission Sets** agrega:
   - `EXTEN. MGT. - ADMIN`;
   - `D365 AUTOMATION`.

   No le des `SUPER` (Business Central no lo permite a aplicaciones, y no hace falta).

Esto crea un **usuario de aplicación**, que **no consume licencia de Business Central**.

### 2.6 Configurar GitHub

1. En GitHub: repositorio › **Settings** › **Environments** › **New environment** › nombre `bc-sandbox`.
2. Opcional pero recomendado: en **Deployment protection rules** activa **Required reviewers** y pon a quien deba aprobar cada instalación.
3. En **Environment variables** agrega:
   - `BC_TENANT_ID` = Directory (tenant) ID
   - `BC_CLIENT_ID` = Application (client) ID
4. Sólo si usas la alternativa con secreto: en **Environment secrets** agrega `BC_CLIENT_SECRET` con el Value del secreto.

Desde la terminal (los ID no son secretos):

```bash
gh variable set BC_TENANT_ID --env bc-sandbox --body "<directory-tenant-id>"
```

```bash
gh variable set BC_CLIENT_ID --env bc-sandbox --body "<application-client-id>"
```

### 2.7 Probar e instalar

1. **Actions** › **Business Central sandbox en línea** › **Run workflow**.
2. Primero corre con acción **probar**. Revisa la conexión y lista los ambientes que ve la aplicación.
3. Si sale bien, córrelo con acción **instalar**, el nombre del ambiente y la edición (Empresarial o Suscripción). Compila, sube primero el asistente Kosmo y luego el `.app` de la edición con la API del centro de administración y espera a que diga «Instalada».

Desde la terminal:

```bash
gh workflow run "Business Central sandbox en línea" -f accion=probar -f ambiente=Sandbox
```

```bash
gh workflow run "Business Central sandbox en línea" -f accion=instalar -f ambiente=Sandbox -f edicion=Empresarial
```

El flujo **sólo instala en ambientes de tipo Sandbox**; si le das el nombre de producción, se detiene.

### 2.8 Problemas frecuentes

| Mensaje | Causa | Qué hacer |
|---|---|---|
| «Falta la variable BC_TENANT_ID» | El entorno `bc-sandbox` no tiene las variables | Paso 2.6 |
| `AADSTS70021` o «No matching federated identity record» | El *subject* de la credencial federada no coincide | Revisa organización, repositorio y que el entorno se llame exactamente `bc-sandbox` |
| `AADSTS7000215` (secreto inválido) | Secreto mal copiado o caducado | Crea otro secreto y actualiza `BC_CLIENT_SECRET` |
| 401 o 403 al probar la conexión | Falta autorizar la app o el consentimiento | Pasos 2.2 (punto 5) y 2.4 |
| La instalación falla por permisos | La app no tiene permisos dentro del ambiente | Paso 2.5 |
| La instalación falla porque la versión ya existe | Se subió la misma versión | Sube la versión en `bc-extension/app/app.json` (y en `ediciones/lite/app.json`) |

### 2.9 Qué no hace el sandbox

- **No corre las pruebas AL ni toma capturas automáticas.** Una aplicación de Entra no puede abrir el cliente web; eso lo hace el contenedor (Parte 1), que tiene el mismo cliente web que Business Central en línea.
- Para ver la extensión en el sandbox, entra tú con tu usuario: busca «Bandeja KOSMOS AI». La primera vez te pedirá aceptar los términos.

### 2.10 Quitar el acceso

- En Entra: borra la credencial federada o el secreto, o la aplicación completa.
- En el centro de administración: quita la app de **Authorized Microsoft Entra apps**.
- En Business Central: pon la app en **Disabled** en **Microsoft Entra applications**.

---

## Nota sobre la API de Microsoft

El flujo usa la **API del centro de administración** (`/admin/v2.29/.../apps/pteInstall`). La ruta anterior, `extensionUpload` de la API de automatización, está marcada como obsoleta por Microsoft y se retirará en 2027.

Referencias en Microsoft Learn:
- *Business Central Administration Center API* (autenticación con aplicaciones de Entra);
- *Manage apps* en esa API (`pteInstall` y `operations`);
- *Using service-to-service authentication* (página Microsoft Entra applications, permisos `D365 AUTOMATION` y `EXTEN. MGT. - ADMIN`).
