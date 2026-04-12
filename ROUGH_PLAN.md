This repository will be used to create a Moqui submodule (./moqui-pi) that translates the           
architectural ideas of Pi-Mono (./pi-mono) into the Moqui ERP environment. Files become Moqui       
Content entities, opensearch provides vectorized search across various sources and GroovyShell      
fills the roll of shell commands from pi-mono. Moqui security primitives are enforced and tools     
can be populated into the shell execution context. In contrast to the existing GroovyShell service in Moqui this would provide a constrained execution context with objects that provide controlled access to services, entities and screens. A service entry point will be provided that allows a prompt to be executed with parameters populated into it and that service will provide pi-mono style processing of tool calls.
