/* Archived starter rule: rules/weedhack_starter.yar */
rule WeedHack_MaaS_Stealer
{
    meta:
        description = "Starter rule for WeedHack-style Minecraft MaaS stealer (stage 1 loader + runtime fetch)"
        author = "zerovexz"
        reference = "Original analysis; built from public reporting. Tune against your own samples before production use."
        family = "WeedHack"
    strings:
        $s1 = "weedhack" nocase
        $s2 = "Hide Item Frame" nocase
        $s3 = "fabric" nocase
        $s4 = "session" nocase
        $s5 = "discord" nocase
        $s6 = "wallet" nocase
    condition:
        $s1 or ($s2 and $s3) or ($s3 and $s4 and ($s5 or $s6))
}
