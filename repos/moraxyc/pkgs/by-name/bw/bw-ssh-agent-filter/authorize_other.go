//go:build !darwin && !linux

package main

import "errors"

func newPlatformAuthorizer() authorizer {
	return unsupportedAuthorizer{}
}

type unsupportedAuthorizer struct{}

func (unsupportedAuthorizer) Authorize(fingerprint, comment string, flags uint32) error {
	return errors.New("platform authentication is unsupported on this system")
}
