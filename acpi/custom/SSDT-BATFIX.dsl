/*
 * SSDT-BATFIX — NHJ-W11H-CE2 (Celeron N4020), sessão 4 (2026-12-14)
 * Problema: ao tirar o carregador o EC às vezes entrega capacidade restante 0 em _BST; o SMCBatteryManager troca 0 por 1 mAh
 * e o powerd liga "Battery Warning: Final" (pmset -g log: "Warning level: 3 ... cap: 0") até o próximo refresh (~2,5 min).
 * Correção (só sobre o _BST original, renomeado para XBST pelo OpenCore; uma ocorrência no DSDT):
 *   - restante 0/inválido -> B1DC * BPCN / 100 (porcentagem do EC, como no SSDT-BATT do Y13) ou o último valor válido;
 *   - consumo B1CR com bit 15 -> valor 16 bits com sinal (como no Y13);
 *   - bit "crítico" ignorado se o restante for maior que a capacidade baixa (_BIF[6] = B1FC/25).
 * Tudo o mais é o _BST do firmware. ZCNT conta quantas vezes o EC entregou 0 (diagnóstico).
 */
DefinitionBlock ("", "SSDT", 2, "GLK", "BATFIX", 0x00001000)
{
    External (_SB_.PCI0.SBRG.H_EC.BAT0, DeviceObj)
    External (_SB_.PCI0.SBRG.H_EC.BAT0.XBST, MethodObj)    // 0 Arguments
    External (_SB_.PCI0.SBRG.H_EC.B1DC, FieldUnitObj)
    External (_SB_.PCI0.SBRG.H_EC.B1FC, FieldUnitObj)
    External (_SB_.PCI0.SBRG.H_EC.BPCN, FieldUnitObj)

    Scope (_SB.PCI0.SBRG.H_EC.BAT0)
    {
        Name (LRCP, Zero)
        Name (ZCNT, Zero)

        Method (_BST, 0, Serialized)  // _BST: Battery Status
        {
            Local0 = XBST ()
            Local1 = DerefOf (Local0 [One])
            If (((Local1 != Ones) && (Local1 & 0x8000)))
            {
                Local0 [One] = (0x00010000 - (Local1 & 0xFFFF))
            }

            Local2 = DerefOf (Local0 [0x02])
            If (((Local2 == Zero) || ((Local2 == Ones) || (Local2 == 0xFFFF))))
            {
                ZCNT++
                Local3 = ((\_SB.PCI0.SBRG.H_EC.B1DC * \_SB.PCI0.SBRG.H_EC.BPCN) / 0x64)
                If (((Local3 == Zero) || (Local3 > \_SB.PCI0.SBRG.H_EC.B1DC)))
                {
                    Local3 = LRCP
                }
                If (Local3)
                {
                    Local0 [0x02] = Local3
                }
            }
            Else
            {
                LRCP = Local2
            }

            Local4 = DerefOf (Local0 [Zero])
            If (((Local4 & 0x04) && (DerefOf (Local0 [0x02]) > (\_SB.PCI0.SBRG.H_EC.B1FC / 0x19))))
            {
                Local0 [Zero] = (Local4 & 0x03)
            }
            Return (Local0)
        }
    }
}
