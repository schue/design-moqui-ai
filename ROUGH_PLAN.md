This repository will be used to create a Moqui submodule (./moqui-pi) that translates the           
architectural ideas of Pi-Mono (./pi-mono) into the Moqui ERP environment. Files become Moqui       
Content entities, opensearch provides vectorized search across various sources and GroovyShell      
fills the roll of shell commands from pi-mono. Moqui security primitives are enforced and tools     
can be populated into the shell execution context. In contrast to the existing GroovyShell service in Moqui this would provide a constrained execution context with objects that provide controlled access to services, entities and screens.

Extensions leverage Moqui's native ECA/SECA framework: SECAs intercept prompt and tool service   
calls for permission gates and audit logging, while ECAs react to Content entity changes for        
compaction triggers and session state notifications. This uses patterns Moqui developers already    
know rather than introducing new extension infrastructure.

A previous effort at implementing Moqui MCP is provided for reference. That effort found that the
Moqui Screen system provides the most complete role based protection for doing work. An object
should be exposed into the GroovyShell environment that allows an agent easy access to Moqui
screens but constrained to their logged in user role when executed.

Ideally prompts would be treated as a new class of service engine allowing plain english business
logic to be written in Moqui actions and executed with parameters populated into it and processed
in a pi-mono style.
