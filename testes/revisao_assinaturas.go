package main

import (
	"crypto/sha3"
	"encoding/base64"
	"encoding/binary"
	"fmt"
	"os"

	"github.com/cloudflare/circl/sign/schemes"
)

func digest(message string) []byte {
	h := sha3.New512()
	h.Write([]byte("XPolio-PQC-Signature-v1"))
	h.Write([]byte{0})
	for _, part := range []string{"ML-DSA-65+Ed25519", message} {
		var size [8]byte
		binary.BigEndian.PutUint64(size[:], uint64(len(part)))
		h.Write(size[:])
		h.Write([]byte(part))
	}
	return h.Sum(nil)
}

func verify(key, message, signature string) bool {
	pk, err := base64.StdEncoding.DecodeString(key)
	if err != nil {
		return false
	}
	sig, err := base64.StdEncoding.DecodeString(signature)
	if err != nil {
		return false
	}
	traditional, postquantum := schemes.ByName("Ed25519"), schemes.ByName("ML-DSA-65")
	n, s := traditional.PublicKeySize(), traditional.SignatureSize()
	if len(pk) != n+postquantum.PublicKeySize() || len(sig) != s+postquantum.SignatureSize() {
		return false
	}
	tk, err := traditional.UnmarshalBinaryPublicKey(pk[:n])
	if err != nil {
		return false
	}
	qk, err := postquantum.UnmarshalBinaryPublicKey(pk[n:])
	if err != nil {
		return false
	}
	d := digest(message)
	return traditional.Verify(tk, d, sig[:s], nil) && postquantum.Verify(qk, d, sig[s:], nil)
}

func main() {
	if len(os.Args) != 4 {
		fmt.Fprintln(os.Stderr, "uso: revisao-assinaturas chave_publica mensagem assinatura")
		os.Exit(2)
	}
	if !verify(os.Args[1], os.Args[2], os.Args[3]) {
		fmt.Println("falha: assinatura")
		os.Exit(1)
	}
	fmt.Println("ok")
}
