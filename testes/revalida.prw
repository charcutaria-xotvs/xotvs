#include "../cadeia.prw"
// Refaz a cadeia ativa do banco desde a genese, revalidando tudo (nao e teste da suite: exige um banco).
User Function Revalida()
    Local cErro := ""
    Local nT := Seconds()
    If !Empty(U_XoBancoInicia())
        UserException("rede")
    EndIf
    cErro := U_XoReconstroi(U_XoTopo()[2], .T.)
    ConOut("erro='" + cErro + "' topo " + cValToChar(U_XoTopo()[1]) + " em " + cValToChar(Seconds() - nT) + " s")
Return
