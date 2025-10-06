@echo off
setlocal enabledelayedexpansion

::Add the number of repositories to download; it is used to verify and compare for certain issues
set "total_repo_count=5" 

set currentDir=%cd%
set CSV_FILE=%currentDir%\sast.csv
set "Zip_DOWNLOAD_FOLDER=%currentDir%\sast_files_zipped"
::Generate a Personal Access Token (PAT) to authenticate and download your repositories. Create the PAT with download-only permissions.”
set PAT_FILE=%currentDir%\add_PAT_here.txt

::update below fields 
::"organization" name
::"project" name
::"Git_repository" name
::"branch" name
::this set url will check if the PAT token is valid and able to verify the repo is correct or not with http return code 200
set "url=https://dev.azure.com/organization/project/_apis/git/repositories/Git_repository/items?scopePath=/&versionDescriptor.version=branch&$format=zip&api-version=6.1-preview.1"
powershell -Command "Write-Host '**************************************************************************************************' -ForegroundColor Green"
powershell -Command "Write-Host '*********************** Running 1)download_branches_from_azure.bat script ************************' -ForegroundColor Green"
powershell -Command "Write-Host '**************************************************************************************************' -ForegroundColor Green"
echo.
echo.

:: Check if PAT file exists and is not empty
if not exist "!PAT_FILE!" (
    powershell -Command "Write-Host 'Error: PAT file missing.' -ForegroundColor DarkRed"
    pause
    exit /b
)

:: Read PAT from the file
for /f "usebackq tokens=*" %%A in ("!PAT_FILE!") do (
    set "PAT=%%A"
)

:: Check if PAT is empty
if "!PAT!"=="" (
    powershell -Command "Write-Host 'Error: PAT is empty. Please check the PAT file.' -ForegroundColor DarkRed"
    pause
    exit /b
)

:: Validate PAT with a test request

curl -u :!PAT! -s -o nul -w "%%{http_code}" !url! > temp_response.txt

for /f "tokens=*" %%A in (temp_response.txt) do (
    set "HTTP_CODE=%%A"
)

if "!HTTP_CODE!" NEQ "200" (
    powershell -Command "Write-Host 'Error: Invalid PAT. Update PAT file: ' -ForegroundColor DarkRed -NoNewline; Write-Host '!PAT_FILE!' -ForegroundColor DarkMagenta"
    pause
    exit /b
)

:: Cleanup
del temp_response.txt

:: Validate CSV_FILE existence
if not exist "!CSV_FILE!" (
    powershell -Command "Write-Host 'Error: CSV file missing.' -ForegroundColor DarkRed"
    pause
    exit /b
)

set /a row_count=0
for /f "usebackq tokens=*" %%A in ("%CSV_FILE%") do (
    set /a row_count+=1
)

:: Check if row count is less than defines from line no. 5
if %row_count% LSS !total_repo_count! (
    echo.
    powershell -Command "Write-Host 'Warning: Only ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!row_count! ' -ForegroundColor DarkGreen -NoNewline; Write-Host 'repositories found in sast.csv Expected:' -ForegroundColor DarkYellow -NoNewline; Write-Host '!total_repo_count!' -ForegroundColor DarkGreen"
    powershell -Command "Write-Host 'wish to proceed with ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!row_count! ' -ForegroundColor DarkGreen -NoNewline; Write-Host 'then select Y/y' -ForegroundColor DarkYellow"
    powershell -Command "Write-Host 'if N/n or Nothing is selected then scan will be aborted' -ForegroundColor DarkRed"
    echo.

    set /p user_choice="Do you want to continue with the available repositories? (Y/N): "
    setlocal enabledelayedexpansion
    set "user_choice=!user_choice!"

    if /I "!user_choice!"=="Y" (
        powershell -Command "Write-Host 'Proceeding with !row_count! repositories...' -ForegroundColor DarkGreen"
    ) else (
        powershell -Command "Write-Host 'Process aborted by user.' -ForegroundColor DarkRed"
        pause
        exit /b
    )
    endlocal
)


:: Delete and recreate the download folder
if exist "%Zip_DOWNLOAD_FOLDER%" (
    powershell -Command "Write-Host 'Cleaning up existing folder: ' -ForegroundColor DarkRed -NoNewline; Write-Host '%Zip_DOWNLOAD_FOLDER%' -ForegroundColor DarkGreen"
    del /q "!Zip_DOWNLOAD_FOLDER!\*" 2>nul
    rd /s /q "!Zip_DOWNLOAD_FOLDER!" 2>nul
)
mkdir "%Zip_DOWNLOAD_FOLDER%"
powershell -Command "Write-Host 'Download location is: ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!Zip_DOWNLOAD_FOLDER!' -ForegroundColor DarkGreen"
echo.
powershell -Command "Write-Host '**************************************************************************' -ForegroundColor DarkMagenta"
powershell -Command "Write-Host '******************Downloading related SAST zip files*******************' -ForegroundColor DarkMagenta"
powershell -Command "Write-Host '**************************************************************************' -ForegroundColor DarkMagenta"
echo.

:: Process CSV File
set /a count=0
for /f "tokens=1,2,3,4 delims=," %%A in (%CSV_FILE%) do (
    set /a count+=1
    set "Repo=%%A"
    set "branch=%%B"
    set "url=%%C"
    set "folderCategory=%%D"

    :: Skip if any field is empty
    if "!Repo!"=="" (
        powershell -Command "Write-Host 'Skipping empty repository entry in CSV' -ForegroundColor DarkRed"
        continue
    )

    :: Display processing info
    powershell -Command "Write-Host 'Processing Repo: ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!Repo!' -ForegroundColor DarkCyan"
    powershell -Command "Write-Host 'Branch: ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!branch!' -ForegroundColor DarkCyan"
    powershell -Command "Write-Host 'Downloading from URL: ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!url!' -ForegroundColor DarkCyan"
    :: Download zip file
    curl -u :!PAT! -L -o "%Zip_DOWNLOAD_FOLDER%\!Repo!.zip" "!url!/items?scopePath=/&versionDescriptor.version=!branch!&$format=zip&api-version=6.1-preview.1"
    powershell -Command "Write-Host '*********************************************************************************************************************************' -ForegroundColor DarkGreen"
    powershell -Command "Write-Host '!count!/!row_count! ' -ForegroundColor DarkBlue -NoNewline; Write-Host 'downloaded ' -ForegroundColor DarkYellow -NoNewline; Write-Host '!folderCategory! ' -ForegroundColor DarkMagenta -NoNewline; Write-Host 'zip file save location: ' -ForegroundColor DarkYellow -NoNewline; Write-Host '%Zip_DOWNLOAD_FOLDER%\!Repo!.zip' -ForegroundColor DarkGreen"
    powershell -Command "Write-Host '*********************************************************************************************************************************' -ForegroundColor DarkGreen"
    echo.
    echo.

    :: Verify for wrong/corrupted zip file
    :: file size should be more than 1KB
    for %%F in ("%Zip_DOWNLOAD_FOLDER%\!Repo!.zip") do (
        set "file=%%~fF"
        
        :: Check if file exists
        if not exist "!file!" (
            powershell -Command "Write-Host 'Error: File !file! not found!' -ForegroundColor DarkRed"
            exit /b
        )

       set "size=%%~zF"
       set /a size_kb=!size! / 1024
	   set /a "threshold=1024"

        if !size! LSS !threshold! (
            powershell -Command "Write-Host 'Recheck %Zip_DOWNLOAD_FOLDER%\!Repo!.zip! <-> branch name: !branch! <-> file_size (!size_kb! KB)' -ForegroundColor Red"
			::del %Zip_DOWNLOAD_FOLDER%\!Repo!.zip!
            echo.
            exit /b
        ) else (
            powershell -Command "Write-Host 'No issue in %Zip_DOWNLOAD_FOLDER%\!Repo!.zip <-> branch name: !branch! <-> file_size: (!size_kb! KB)' -ForegroundColor DarkGreen"
            echo.
        )
    )
)

:: Script complete
powershell -Command "Write-Host '**************************************************************************' -ForegroundColor DarkGreen"
powershell -Command "Write-Host '********** Download completed for all repositories! ***********************' -ForegroundColor DarkGreen"
powershell -Command "Write-Host '**************************************************************************' -ForegroundColor DarkGreen"
pause
