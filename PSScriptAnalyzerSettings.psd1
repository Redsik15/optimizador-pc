@{
    # Reglas que no aplican a este proyecto:
    ExcludeRules = @(
        # Las funciones usan verbos en español (Aplicar-Perfil, Limpiar-Categoria...) a propósito.
        'PSUseApprovedVerbs',
        # Es una herramienta interactiva: Write-Host muestra el registro en la consola.
        'PSAvoidUsingWriteHost',
        # Las funciones Set-* cambian ajustes del usuario a pedido; no son cmdlets de módulo.
        'PSUseShouldProcessForStateChangingFunctions',
        # Nombres de funciones en plural (Set-SitiosBloqueados...) por legibilidad en español.
        'PSUseSingularNouns'
    )
}
