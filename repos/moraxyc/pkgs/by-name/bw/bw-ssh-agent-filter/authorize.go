package main

type authorizer interface {
	Authorize(fingerprint, comment string, flags uint32) error
}

type noopAuthorizer struct{}

func (noopAuthorizer) Authorize(fingerprint, comment string, flags uint32) error {
	return nil
}
