@echo off
setlocal
REM ==============================================================================
REM F.A.M.A. - Script de Arranque Rapido para Windows (cmd / PowerShell)
REM ==============================================================================
chcp 65001 >nul
title F.A.M.A. - Framework Bioacustico MLOps

echo ===================================================================
echo    F.A.M.A. - Framework MLOps Hibrido para Clasificacion Bioacustica
echo ===================================================================

REM 1. Verificar presencia de Docker
where docker >nul 2>nul
if %errorlevel% neq 0 (
    echo [ERROR] Docker no esta instalado o no se encuentra en el PATH del sistema.
    echo Por favor descargue e instale Docker Desktop: https://docs.docker.com/desktop/setup/install/windows-install/
    pause
    exit /b 1
)

REM 2. Verificar si Docker Desktop esta ejecutandose
docker info >nul 2>nul
if %errorlevel% neq 0 (
    echo [ERROR] Docker Desktop no esta en ejecucion.
    echo Inicie Docker Desktop y vuelva a intentar ejecutar este script.
    pause
    exit /b 1
)

REM 3. Asegurar que las carpetas de volumenes existan
if not exist "backend\checkpoints" mkdir "backend\checkpoints"
if not exist "backend\data" mkdir "backend\data"

REM 4. Iniciar y construir contenedores
echo [1/3] Construyendo e iniciando contenedores en segundo plano...
docker compose up -d --build

if %errorlevel% neq 0 (
    echo [ERROR] Hubo un problema al iniciar los contenedores con docker compose.
    pause
    exit /b %errorlevel%
)

echo.
echo [2/3] Verificando estado de los servicios...
docker compose ps

echo.
echo ===================================================================
echo    ¡F.A.M.A. se ha iniciado exitosamente!
echo ===================================================================
call :published_url frontend 3000 "Aplicacion Web (Frontend):"
call :published_url backend 8000 "Documentacion API (FastAPI):" /docs
echo   - Base de Datos (PostgreSQL):   red interna de Compose (db:5432)
echo.
echo Comandos utiles:
echo   - Ver logs en vivo:             docker compose logs -f
echo   - Detener el sistema:           docker compose down
echo ===================================================================
echo.
pause
exit /b 0

:published_url
set "PUBLISHED_BINDING="
for /f "delims=" %%B in ('docker compose port %~1 %~2 2^>nul') do if not defined PUBLISHED_BINDING set "PUBLISHED_BINDING=%%B"
if not defined PUBLISHED_BINDING exit /b 0
if "%PUBLISHED_BINDING:~-2%"==":0" exit /b 0
if "%PUBLISHED_BINDING:~0,8%"=="0.0.0.0:" set "PUBLISHED_BINDING=localhost:%PUBLISHED_BINDING:~8%"
if "%PUBLISHED_BINDING:~0,5%"=="[::]:" set "PUBLISHED_BINDING=localhost:%PUBLISHED_BINDING:~5%"
if "%PUBLISHED_BINDING:~0,3%"==":::" set "PUBLISHED_BINDING=localhost:%PUBLISHED_BINDING:~3%"
echo   - %~3 http://%PUBLISHED_BINDING%%~4
exit /b 0
