with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Ordered_Maps;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_01 is

   subtype IDs is Positive;
   subtype Frequencies is Positive;

   package ID_Lists is new Ada.Containers.Doubly_Linked_Lists (IDs);
   use ID_Lists;

   package Histograms is new Ada.Containers.Ordered_Maps (IDs, Frequencies);
   use Histograms;

   type Frequency_Element is record
      ID : IDs;
      Frequency : Frequencies;
   end record; -- Frequency_Element

   function "<" (Left, Right : Frequency_Element) return Boolean is
      (Left.Frequency < Right.Frequency);

   package Frequency_Lists is new
     Ada.Containers.Doubly_Linked_Lists (Frequency_Element);
   use Frequency_Lists;

   package Frequency_Sort is new Frequency_Lists.Generic_Sorting;

   procedure Read_Input (ID_List : out ID_Lists.List) is

      Input_File : File_Type;
      Text : Unbounded_String;

   begin -- Read_Input
      Clear (ID_List);
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_01.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         Append (ID_List, IDs'Value (To_String (Text)));
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   function Part_One (Frequency_List : in Frequency_Lists.List) return Positive is

   Product : Positive := 1;
   F : Frequency_Lists.Cursor;

   begin -- Part_One
      F := Last (Frequency_List);
      for C in Positive range 1 .. 3 loop
         Product := @ * Element (F).ID;
         Previous (F);
      end loop; -- C in Positive range 1 .. 3
      return Product;
   end Part_One;

   function Part_Two (Frequency_List : in Frequency_Lists.List) return Positive is
   
   Product : Positive := 1;
   F : Frequency_Lists.Cursor;

   begin -- Part_Two
      F := First (Frequency_List);
      for C in Positive range 1 .. 3 loop
         Product := @ * Element (F).ID;
         Next (F);
      end loop; -- C in Positive range 1 .. 3
      return Product;
   end  Part_Two;

   ID_List : ID_Lists.List;
   Histogram : Histograms.Map := Histograms.Empty_Map;
   Frequency_List : Frequency_Lists.List := Frequency_Lists.Empty_List;

begin -- December_01
   Read_Input (ID_List);
      for I in Iterate (ID_List) loop
         if Contains (Histogram, Element (I)) then
            Histogram (Element (I)) := Histogram (Element (I)) + 1;
         else
            Insert (Histogram, Element (I), 1);
         end if; -- Contains (Histogram, Element (I))
      end loop; -- I in Iterate (ID_List)
      for H in Iterate (Histogram) loop
         Append (Frequency_List, (Key (H), Element (H)));
      end loop; -- H in Iterate (Histogram)
      Frequency_Sort.Sort (Frequency_List);
   Put_Line ("Part One:" & Part_One (Frequency_List)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two:" & Part_Two (Frequency_List)'Img);
   Put_CPU_Time;
end December_01;
