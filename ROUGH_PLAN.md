This repository will be used to create a Moqui submodule (./moqui-pi) that translates the           
architectural ideas of Pi-Mono (./pi-mono) into the Moqui ERP environment. Files become Moqui       
Content entities, opensearch provides vectorized search across various sources and GroovyShell      
fills the roll of shell commands from pi-mono. Moqui security primitives are enforced and tools     
can be populated into the shell execution context. In contrast to the existing GroovyShell service in Moqui this would provide a constrained execution context with objects that provide controlled access to services, entities and screens.

Extensions leverage Moqui's native ECA/SECA framework: SECAs intercept prompt and tool service   
calls for permission gates and audit logging, while ECAs react to Content entity changes for        
compaction triggers and session state notifications. This uses patterns Moqui developers already    
know rather than introducing new extension infrastructure.

A service entry point will be provided that allows a prompt to be executed with parameters
populated into it and that service will provide pi-mono style processing of tool calls.

Use the ./wiki directory to document research and knowledge related to this task as you work on the PLAN.md. This wiki will be accessible across subsequent runs.
