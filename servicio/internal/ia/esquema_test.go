package ia

import (
	"encoding/json"
	"testing"
)

// La salida estructurada exige que cada objeto declare additionalProperties:false y requiera todas sus propiedades.
func revisar(t *testing.T, ruta string, n map[string]any) {
	if n["type"] == "object" {
		if n["additionalProperties"] != false {
			t.Errorf("%s: falta additionalProperties:false", ruta)
		}
		props, _ := n["properties"].(map[string]any)
		req := map[string]bool{}
		for _, r := range n["required"].([]any) {
			req[r.(string)] = true
		}
		for k, v := range props {
			if !req[k] {
				t.Errorf("%s.%s no está en required", ruta, k)
			}
			revisar(t, ruta+"."+k, v.(map[string]any))
		}
	}
	if it, ok := n["items"].(map[string]any); ok {
		revisar(t, ruta+"[]", it)
	}
}

func TestEsquema(t *testing.T) {
	var n map[string]any
	if err := json.Unmarshal(EsquemaEstadoCuenta, &n); err != nil {
		t.Fatal(err)
	}
	revisar(t, "estado", n)
	var s map[string]any
	if err := json.Unmarshal(esquemaSugerencia, &s); err != nil {
		t.Fatal(err)
	}
	revisar(t, "sugerencia", s)
	var d map[string]any
	if err := json.Unmarshal(EsquemaDocumento, &d); err != nil {
		t.Fatal(err)
	}
	revisar(t, "documento", d)
}
