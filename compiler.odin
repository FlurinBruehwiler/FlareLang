package compiler

import "core:fmt"
import "core:mem"
import "core:slice"

Local :: struct {
	name: string,
	offset: i16 //the offset compared to the procedure start, parameters are negative, locals are 0 or positive
}

define_parameter :: proc(b: ^Block_Builder, name: string, offset: i16){
	b.locals[b.local_count] = Local {
		name = name,
		offset = offset
	}
	b.local_count += 1
}

define_local :: proc(b: ^Block_Builder, name: string){
	b.locals[b.local_count] = Local {
		name = name,
		offset = b.local_count
	}
	b.local_count += 1
}

resolve_local :: proc(b: ^Block_Builder, name: string) -> i16 {
	for i := b.local_count - 1; i >= 0; i -= 1 {
		if b.locals[i].name == name {
			return b.locals[i].offset
		}
	}
	return -1
}

reset_locals :: proc(b: ^Block_Builder){
	slice.fill(b.locals, Local{})
	b.local_count = 0
}

compile_file :: proc(b: ^Block_Builder, file: ^Ast_Node) {
	compile_node(b, file)
}

compile_node :: proc(b: ^Block_Builder, node: ^Ast_Node){
	#partial switch node.type {
		case .File:

			//invoke main procedure
			{
				procedure_invocation: Procedure_Invocation
				procedure_invocation.name = "Main"

				block_add_opcode_i32(b, .Call, 0) //call location is getting filled in later
				procedure_invocation.call_block_location = len(b.code) - 4
				append(&b.procedure_invocations, procedure_invocation)
				
				block_add_opcode(b, .Exit)
			}

			//compile procedures
			for procedure in node.procedures {
				compile_node(b, procedure)
			}

			//linking :)
			for invocation in b.procedure_invocations{
				definition, ok := b.procedure_definitions[invocation.name]
				assert(ok, fmt.tprintf("No procedure named '%v' found", invocation.name))
				block_insert_i32(b, invocation.call_block_location, definition)
			}
		case .Procedure:
			reset_locals(b) //locals are per function
			b.procedure_definitions[node.name.text] = i32(len(b.code))

			for parameter, idx in node.parameters {
				define_parameter(b, parameter.name.text, i16(- len(node.parameters) + idx) - 2) //-2 because the return address and the base pointer come after the parameters
			}

			compile_node(b, node.body)
			block_add_opcode(b, .Return)
		case .Binary_Expression:
			compile_node(b, node.left)
			compile_node(b, node.right)
			
			#partial switch node.operator.kind {
				case .Add:
					block_add_opcode(b, .Add)
				case .Subtract:
					block_add_opcode(b, .Subtract)
				case .Divide:
					block_add_opcode(b, .Divide)
				case .Multiply:
					block_add_opcode(b, .Multiply)
				case .Double_Equal:
					block_add_opcode(b, .Equal)
				case .Not_Equal:
					block_add_opcode(b, .Not_Equal)
				case .Greater:
					block_add_opcode(b, .Greater_Than)
				case .Lesser:
					block_add_opcode(b, .Lesser_Than)
				case .Greater_Equal:
					block_add_opcode(b, .Greater_Equal)
				case .Lesser_Equal:
					block_add_opcode(b, .Lesser_Equal)
				case:
					fmt.printfln("%v", node.operator.kind)
					assert(false, "Operator not supported")
			}
		case .Number_Expression:
			block_add_opcode_i32(b, .Push, node.value)
		case .Identifier_Expression:
			idx := resolve_local(b, node.stringIdentifier)
			assert(idx != -1, fmt.tprintf("Variable '%v' doesn't exit", node.identifier))
			block_add_opcode_i16(b, .Get_Local, idx)
		case .Literal_Expression:
		case .Parenthesis_Expression:
			compile_node(b, node.expression)
		case .Negate_Expression:
		case .Procedure_Invocation_Expression:
			procedure_invocation: Procedure_Invocation
			procedure_invocation.name = node.identifier.stringIdentifier

			for parameter in node.parameters {
				compile_node(b, parameter)
			}

			if node.identifier.stringIdentifier == "Print" {
				block_add_opcode(b, .Print)
			}else{
				block_add_opcode_i32(b, .Call, 0) //call location is getting filled in later
				procedure_invocation.call_block_location = len(b.code) - 4
				append(&b.procedure_invocations, procedure_invocation)

				//todo, we don't really want this if there is no return value, unfortunatly, due to the current architecture, the procedrue symbol is not resolved yet, so we can't know the signature of the procedure :(
				if len(node.parameters) != 0 {
					block_add_opcode_i16(b, .Swap, - i16(len(node.parameters) + 1))
				}

				//todo, remove parameters in a single instruction, currently this is a huge waste..
				for parameter in node.parameters { 
					block_add_opcode(b, .Pop)
				}	
			}
		case .Assignement_Statement:
			compile_node(b, node.right)
			local_identifier := node.left
			idx := resolve_local(b, local_identifier.stringIdentifier)
			block_add_opcode_i16(b, .Set_Local, idx)
		case .Block_Statement:
			for statement in node.statements {
				compile_node(b, statement)
			}
		case .Expression_Statement:
			compile_node(b, node.expression)
		case .If_Statement:
			compile_node(b, node.condition)
			
			if_jump_info := block_add_jump(b, .Jump_If_False)
			
			compile_node(b, node.body)

			else_jump_info: Jump_Info
			if node.else_statement != nil {
				else_jump_info = block_add_jump(b, .Jump)
			}
			
			block_set_jump_location(b, if_jump_info)

			if node.else_statement != nil{
				compile_node(b, node.else_statement)
				block_set_jump_location(b, else_jump_info)
			}

		case .Declaration_Statement:
			compile_node(b, node.expression)
			local_identifier := node.identifier.stringIdentifier
			define_local(b, local_identifier)
		case .For_Statement:

			for_start := len(b.code)

			compile_node(b, node.condition)

			jump_info := block_add_jump(b, .Jump_If_False)

			compile_node(b, node.body)
			block_add_opcode_i32(b, .Jump, -i32(len(b.code) + 5 - for_start))

			block_set_jump_location(b, jump_info)
		case .Return_Statement:
			if node.expression != nil {
				compile_node(b, node.expression)
				block_add_opcode(b, .Return_Value)	
			}else{
				block_add_opcode(b, .Return)	
			}
		case .Increment_Statement:
			compile_node(b, node.identifier)
			block_add_opcode_i32(b, .Push, 1)
			block_add_opcode(b, .Add)
			idx := resolve_local(b, node.identifier.stringIdentifier)
			block_add_opcode_i16(b, .Set_Local, idx)
		case .Decrement_Statement:
			compile_node(b, node.identifier)
			block_add_opcode_i32(b, .Push, 1)
			block_add_opcode(b, .Subtract)
			idx := resolve_local(b, node.identifier.stringIdentifier)
			block_add_opcode_i16(b, .Set_Local, idx)
		case:
			fmt.printfln("%v", typeid_of(type_of(node)))
	}
}