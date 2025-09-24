# ===============================
# Script para agregar usuarios a Active Directory
# Compatible con Windows Server 2022
# ===============================

# Configuración de la OU donde se crearán los usuarios
$OU = "OU=Usuarios,DC=lab,DC=local"   # Ajusta según tu dominio
$Dominio = "lab.local"
$Contrasena = ConvertTo-SecureString "P@ssw0rd123" -AsPlainText -Force  # Contraseña por defecto

# Verificar si el módulo de Active Directory está instalado
if (-not (Get-Module -Name ActiveDirectory -ListAvailable)) {
    Write-Host "Instalando módulo de Active Directory..."
    Install-WindowsFeature RSAT-AD-PowerShell
}

# Importar el módulo de Active Directory
Import-Module ActiveDirectory

# Comprobar si existe un archivo CSV con usuarios
$CSVFile = ".\usuarios.csv"
if (Test-Path $CSVFile) {
    Write-Host "Cargando usuarios desde el archivo CSV..."
    $Usuarios = Import-Csv $CSVFile -Encoding UTF8
} else {
    Write-Host "No se encontró el archivo CSV. Se usará la lista por defecto."
    $Usuarios = @(
        @{Nombre="Empleado"; Apellido="Uno"; Usuario="empleado1"; Grupo="Usuarios"}
        @{Nombre="Empleado"; Apellido="Dos"; Usuario="empleado2"; Grupo="Usuarios"}
        @{Nombre="IT"; Apellido="HelpDesk"; Usuario="ithelpdesk"; Grupo="IT"}
        @{Nombre="Finanzas"; Apellido="Departamento"; Usuario="finanzas"; Grupo="Finanzas"}
        @{Nombre="Admin"; Apellido="TI"; Usuario="adminti"; Grupo="AdminTI"}
    )
}

# Procesar cada usuario
foreach ($Usuario in $Usuarios) {

    # Limpieza y validación de los datos provenientes del CSV
    $nombre = $Usuario.Nombre.Trim()
    $apellido = $Usuario.Apellido.Trim()
    $SamAccountName = $Usuario.Usuario.Trim()
    $DisplayName = "$nombre $apellido"
    $Email = "$SamAccountName@$Dominio"
    
    # Validar la propiedad "Grupo": si no existe o está vacía, asignar "Usuarios"
    if ( $Usuario.PSObject.Properties["Grupo"] -and -not [string]::IsNullOrEmpty($Usuario.Grupo.Trim()) ) {
        $groupName = $Usuario.Grupo.Trim()
    }
    else {
        Write-Host "No se encontró la propiedad 'Grupo' o está vacía para el usuario $($SamAccountName). Se asignará el grupo 'Usuarios'."
        $groupName = "Usuarios"
    }
    
    # Verificar si el usuario ya existe
    if (Get-ADUser -Filter {SamAccountName -eq $SamAccountName} -ErrorAction SilentlyContinue) {
        Write-Host "El usuario $($SamAccountName) ya existe. Saltando..."
    } else {
        try {
            # Crear el usuario
            New-ADUser -SamAccountName $SamAccountName `
                       -UserPrincipalName "$SamAccountName@$Dominio" `
                       -Name $DisplayName `
                       -GivenName $nombre `
                       -Surname $apellido `
                       -DisplayName $DisplayName `
                       -EmailAddress $Email `
                       -Path $OU `
                       -AccountPassword $Contrasena `
                       -Enabled $true `
                       -ChangePasswordAtLogon $true

            Write-Host "Usuario $($SamAccountName) creado correctamente."
        }
        catch {
            $errMsg = $_.Exception.Message
            Write-Host "Error al crear el usuario $($SamAccountName): $($errMsg)"
        }
    }

    # Agregar el usuario al grupo correspondiente
    try {
        # Intentar obtener el grupo por nombre
        $adGroup = Get-ADGroup -Filter {Name -eq $groupName} -ErrorAction Stop
    }
    catch {
        Write-Host "Grupo '$($groupName)' no encontrado. Se creará el grupo..."
        try {
            $adGroup = New-ADGroup -Name $groupName -GroupScope Global -Path $OU -ErrorAction Stop
            Write-Host "Grupo '$($groupName)' creado."
        }
        catch {
            $errMsg = $_.Exception.Message
            Write-Host "Error al crear el grupo '$($groupName)': $($errMsg)"
            continue
        }
    }
    try {
        Add-ADGroupMember -Identity $groupName -Members $SamAccountName -ErrorAction Stop
        Write-Host "Usuario $($SamAccountName) añadido al grupo '$($groupName)'."
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host "Error al agregar el usuario $($SamAccountName) al grupo '$($groupName)': $($errMsg)"
    }
}

Write-Host "Proceso completado."
