# For the trials: saves a password as the program does, in Windows' Credential Manager.
Add-Type -Namespace Native -Name Vault -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct Cred { public uint Flags, Type; public string Target, Comment; public long Written; public uint Size; public IntPtr Blob; public uint Persist, Count; public IntPtr Attributes; public string Alias, User; }
[DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CredWriteW(ref Cred c, uint flags);
public static bool Put(string target, string secret) {
    byte[] b = System.Text.Encoding.UTF8.GetBytes(secret);
    IntPtr p = Marshal.AllocHGlobal(b.Length);
    Marshal.Copy(b, 0, p, b.Length);
    Cred c = new Cred { Type = 1, Target = target, User = "BloodyTerm", Size = (uint)b.Length, Blob = p, Persist = 2 };
    bool ok = CredWriteW(ref c, 0);
    Marshal.FreeHGlobal(p);
    return ok;
}
'@
