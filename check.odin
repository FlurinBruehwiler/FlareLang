package compiler

Symbol_Procedure :: struct {
	ast_proc: ^Ast_Procedure,
	parameter: []Symbol_Parameter,
	return_type: ^Symbol_Type
}

Symbol_Parameter :: struct {
	ast_parameter: ^Ast_Parameter,
	type: ^Symbol_Type
}

Symbol_Type :: struct {
	isInteger: bool,
	name: string
}

Symbol_Package :: struct {
	procedures: []Symbol_Procedure,
	types: []Symbol_Type
}

//typechecking
check :: proc(file: ^Ast_File) -> []string {

	pkg := new(Symbol_Package)
	pkg.procedures = make([]Symbol_Procedure, len(file.procedures))
	types := make([dynamic]Symbol_Type)

	append(&types, Symbol_Type {
		isInteger = true,
		name = "int"
	})

	for i := 0; i < len(file.procedures); i += 1 {
		pkg.procedures[i] = check_procedure(file.procedures[i], pkg)
	}

	pkg.types = types[:]

	return []string{}
}

get_type_symbol :: proc(identifier: string, pkg: ^Symbol_Package) -> ^Symbol_Type {
	for &t in pkg.types {
		if t.name == identifier {
			return &t
		}
	}

	return nil
}

check_procedure :: proc(procedure: ^Ast_Procedure, pkg: ^Symbol_Package) -> Symbol_Procedure{
	
	symbol_procedure := Symbol_Procedure{}

	symbol_procedure.return_type = get_type_symbol(procedure.type_identifier.text, pkg)
	symbol_procedure.parameter = make([]Symbol_Parameter, len(procedure.parameters))

	for i := 0; i < len(procedure.parameters); i += 1 {
		ast_parameter := procedure.parameters[i]

		symbol_procedure.parameter[i] = Symbol_Parameter {
			ast_parameter = ast_parameter,
			type = get_type_symbol(ast_parameter.type_identifier.text, pkg)
		}
		
	}

	body_visitor := Visitor {
		visit = check_body_node
	}

	walk(&body_visitor, procedure.body, 0)

	return symbol_procedure
}

check_body_node :: proc(visitor: ^Visitor, node: Ast_Node, nesting: int) -> ^Visitor {
	


	return visitor
}