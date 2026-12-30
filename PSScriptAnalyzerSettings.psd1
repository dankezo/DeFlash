@{
    # Rules that catch real bugs in agent-generated PowerShell.
    # Style-only rules are deliberately off: DeFlash optimizes for
    # correctness on a weak executor, not formatting debates.
    IncludeRules = @(
        'PSAvoidUsingInvokeExpression',
        'PSAvoidUsingCmdletAliases',
        'PSAvoidGlobalVars',
        'PSAvoidUsingEmptyCatchBlock',
        'PSAvoidUsingPlainTextForPassword',
        'PSAvoidUsingConvertToSecureStringWithPlainText',
        'PSUseDeclaredVarsMoreThanAssignments',
        'PSPossibleIncorrectComparisonWithNull',
        'PSReviewUnusedParameter',
        'PSUseShouldProcessForStateChangingFunctions'
    )
    ExcludeRules = @(
        # Write-DeFlashResult writes to the pipeline by design (RESULT line).
        'PSAvoidUsingWriteHost'
    )
}
