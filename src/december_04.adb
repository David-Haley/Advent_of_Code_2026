with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers.Doubly_Linked_Lists;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_04 is

   subtype Bar_Codes is Unbounded_String;

   package Bar_Code_Stores is new
     Ada.Containers.Doubly_Linked_Lists (Bar_Codes);
   use Bar_Code_Stores;

   procedure Read_Input (Bar_Code_Store : out Bar_Code_Stores.List) is

      Input_File : File_Type;
      Text : Unbounded_String;

   begin -- Read_Input
      Clear (Bar_Code_Store);
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_04.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         Append (Bar_Code_Store, Text);
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   function Is_Valid (Instructions : in Unbounded_String;
                      Bar_Code : in Bar_Codes) return Boolean is

      Printed : Bar_Codes := Null_Unbounded_String;
      Result : Boolean := True;

   begin -- Is_Valid
      while Length (Printed) < Length (Bar_Code) loop
         Printed := @ & Instructions;
      end loop; -- Length (Printed) < Length (Bar_Code)
      for I in Positive range 1 .. Length (Bar_Code) loop
         Result := @ and then (Element (Bar_Code, I) = '?' or else
                               Element (Bar_Code, I) = Element (Printed, I));
      end loop; -- I in Positive range 1 .. Length (Bar_Code)
      return Result;
   end Is_Valid;

   function Build (Bar_Code : in Bar_Codes;
                   P : in Positive) return Unbounded_String is

      --  Returns the only candidate instruction list of length P, each
      --  instruction is the first known colour in its residue class, 'r' if
      --  the whole class is unreadable.

      Instructions : Unbounded_String := P * 'r';
      J : Positive;

   begin -- Build
      for K in Positive range 1 .. P loop
         J := K;
         while J <= Length (Bar_Code) and then Element (Bar_Code, J) = '?' loop
            J := @ + P;
         end loop; -- J <= Length (Bar_Code) and then ...
         if J <= Length (Bar_Code) then
            Replace_Element (Instructions, K, Element (Bar_Code, J));
         end if; -- J <= Length (Bar_Code)
      end loop; -- K in Positive range 1 .. P
      return Instructions;
   end Build;

   function Shortest (Bar_Code : in Bar_Codes) return Natural is

   begin -- Shortest
      for P in Positive range 1 .. Length (Bar_Code) loop
         if Is_Valid (Build (Bar_Code, P), Bar_Code) then
            return P;
         end if; -- Is_Valid (Build (Bar_Code, P), Bar_Code)
      end loop; -- P in Positive range 1 .. Length (Bar_Code)
      return 0; -- only reachable for an empty Bar_Code
   end Shortest;

   Bar_Code_Store : Bar_Code_Stores.List;
   Bar_Code_2 : Unbounded_String := Null_Unbounded_String;
   Sum : Natural := 0;

begin -- December_04
   Read_Input (Bar_Code_Store);
   for Bar_Code of Bar_Code_Store loop
      Sum := @ + Shortest (Bar_Code);
   end loop; -- Bar_Code of Bar_Code_Store
   Put_Line ("Part One :" & Sum'Img);
   Put_CPU_Time;
   for B in Iterate (Bar_Code_Store) loop
      Bar_Code_2 := @ & Element (B);
   end loop; -- B in Iterate (Bar_Code_Store)
   Put_Line ("Part Two :" & Shortest (Bar_Code_2)'Img);
   Put_CPU_Time;
end December_04;
